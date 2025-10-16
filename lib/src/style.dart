import 'package:flutter/material.dart';
/// Visual style knobs for the chart
class HeartRateChartStyle {
  final Color? gridColor;          // null => derive from Theme.outlineVariant
  final Color? barColor;           // null => default Apple Health pink
  final Color? spikeColor;         // null => barColor
  final Color? tooltipBg;          // null => Theme.colorScheme.surface
  final Color? tooltipBorder;      // null => gridColor with opacity
  final TextStyle? tooltipTextStyle;  // null => Theme.labelMedium
  final TextStyle? axisLabelStyle;    // null => Theme.labelSmall

  final double barRadius;          // rrect corner radius
  final double barWidthFactor;     // width fraction of bucket (0..1)
  final double spikeRadius;        // spike circle radius

  final EdgeInsets padding;        // chart padding

  const HeartRateChartStyle({
    this.gridColor,
    this.barColor,
    this.spikeColor,
    this.tooltipBg,
    this.tooltipBorder,
    this.tooltipTextStyle,
    this.axisLabelStyle,
    this.barRadius = 4,
    this.barWidthFactor = 0.5,
    this.spikeRadius = 6,
    this.padding = const EdgeInsets.fromLTRB(40, 12, 12, 22),
  });

  HeartRateChartStyle copyWith({
    Color? gridColor,
    Color? barColor,
    Color? spikeColor,
    Color? tooltipBg,
    Color? tooltipBorder,
    TextStyle? tooltipTextStyle,
    TextStyle? axisLabelStyle,
    double? barRadius,
    double? barWidthFactor,
    double? spikeRadius,
    EdgeInsets? padding,
  }) => HeartRateChartStyle(
    gridColor: gridColor ?? this.gridColor,
    barColor: barColor ?? this.barColor,
    spikeColor: spikeColor ?? this.spikeColor,
    tooltipBg: tooltipBg ?? this.tooltipBg,
    tooltipBorder: tooltipBorder ?? this.tooltipBorder,
    tooltipTextStyle: tooltipTextStyle ?? this.tooltipTextStyle,
    axisLabelStyle: axisLabelStyle ?? this.axisLabelStyle,
    barRadius: barRadius ?? this.barRadius,
    barWidthFactor: barWidthFactor ?? this.barWidthFactor,
    spikeRadius: spikeRadius ?? this.spikeRadius,
    padding: padding ?? this.padding,
  );
}

/// Behavioral/configuration knobs for the chart
class HeartRateChartConfig {
  final Duration bucketDuration;     // e.g., 1h buckets
  final bool showMedianLine;         // draw a median line within bars
  final bool showGridY;              // show horizontal grid
  final bool showGridX;              // show vertical grid at hour ticks
  final bool animate;                // animate on first build
  final Duration animationDuration;
  final Curve animationCurve;

  /// Y axis domain
  final int minY;
  final int maxY;
  final List<int>? yTicks;           // null => [minY, 100, maxY]

  /// X axis ticks (hours)
  final List<int> xHourTicks;        // e.g. [0, 6, 12, 18, 24]

  /// Formatters
  final String Function(int value)? yLabelFormatter;     // e.g., "90" -> "90"
  final String Function(int hour)? xHourLabelFormatter;  // e.g., 6 -> "06"
  final String Function(HeartRateTooltipData data)? tooltipFormatter; // tooltip text

  const HeartRateChartConfig({
    this.bucketDuration = const Duration(hours: 1),
    this.showMedianLine = false,
    this.showGridY = true,
    this.showGridX = true,
    this.animate = true,
    this.animationDuration = const Duration(milliseconds: 600),
    this.animationCurve = Curves.easeOutCubic,
    this.minY = 0,
    this.maxY = 200,
    this.yTicks,
    this.xHourTicks = const [0, 6, 12, 18, 24],
    this.yLabelFormatter,
    this.xHourLabelFormatter,
    this.tooltipFormatter,
  });
}

/// Tooltip data passed to formatter for full control
class HeartRateTooltipData {
  final DateTime start;
  final DateTime end;
  final int minBpm;
  final int maxBpm;
  final int? medianBpm;
  const HeartRateTooltipData({
    required this.start,
    required this.end,
    required this.minBpm,
    required this.maxBpm,
    this.medianBpm,
  });
}
