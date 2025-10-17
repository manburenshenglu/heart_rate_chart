import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'models.dart';
import 'style.dart';

/// heart rate chart widget
/// see [HeartRateChartStyle] and [HeartRateChartConfig] for customization
/// date：2025/10/16 17:43
/// author：jxie
class HeartRateChart extends StatefulWidget {
  const HeartRateChart({
    super.key,
    required this.buckets,
    this.range, // null => today
    this.style = const HeartRateChartStyle(),
    this.config = const HeartRateChartConfig(),
    this.onHoverBucket, // hover/move (desktop/web)
    this.onTapBucket, // tap select (mobile)
  });

  final List<BucketWithSpikes> buckets;
  final DateTimeRange? range;
  final HeartRateChartStyle style;
  final HeartRateChartConfig config;

  final void Function(HeartRateBucket bucket)? onHoverBucket;
  final void Function(HeartRateBucket bucket)? onTapBucket;

  @override
  State<HeartRateChart> createState() => _HeartRateChartState();
}

class _HeartRateChartState extends State<HeartRateChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.config.animationDuration,
  );

  double? _hoverX; // for hover & tooltip

  @override
  void initState() {
    super.initState();
    if (widget.config.animate) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant HeartRateChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.config.animate &&
        (oldWidget.buckets != widget.buckets ||
            oldWidget.config.animationDuration !=
                widget.config.animationDuration)) {
      _ctrl
        ..duration = widget.config.animationDuration
        ..forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  DateTime get _start {
    if (widget.range != null) return widget.range!.start;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _end {
    if (widget.range != null) return widget.range!.end;
    return _start.add(const Duration(days: 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.style;
    final c = widget.config;

    final gridColor =
        s.gridColor ?? theme.colorScheme.outlineVariant.withValues(alpha: 0.6);
    final barColor = s.barColor ?? const Color(0xffff2d55);
    final spikeColor = s.spikeColor ?? barColor;
    final tooltipBg = s.tooltipBg ?? theme.colorScheme.surface;
    final tooltipBorder = s.tooltipBorder ?? gridColor.withValues(alpha: 0.5);
    final tooltipText = s.tooltipTextStyle ??
        theme.textTheme.labelMedium
            ?.copyWith(color: theme.colorScheme.onSurface) ??
        const TextStyle(fontSize: 12);
    final axisStyle = s.axisLabelStyle ??
        theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.outline) ??
        const TextStyle(fontSize: 11, color: Colors.grey);

    return LayoutBuilder(
      builder: (context, constraints) {
        final bucketWidth = (constraints.maxWidth / 24) * s.barWidthFactor;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => setState(() => _hoverX = d.localPosition.dx),
          onPanUpdate: (d) => setState(() => _hoverX = d.localPosition.dx),
          onPanEnd: (_) => setState(() => _hoverX = null),
          onTapDown: (d) => setState(() => _hoverX = d.localPosition.dx),
          onTapUp: (_) => setState(() => _hoverX = null),
          onTap: () {
            final target = _nearestBucket(_hoverX, constraints.biggest, s, c);
            if (target != null && widget.onTapBucket != null) {
              widget.onTapBucket!(target.bucket);
            }
          },
          child: CustomPaint(
            painter: _HeartChartPainter(
              buckets: widget.buckets,
              start: _start,
              end: _end,
              config: c,
              style: s,
              gridColor: gridColor,
              barColor: barColor,
              spikeColor: spikeColor,
              tooltipBg: tooltipBg,
              tooltipBorder: tooltipBorder,
              tooltipTextStyle: tooltipText,
              axisLabelStyle: axisStyle,
              progress:
                  CurvedAnimation(parent: _ctrl, curve: c.animationCurve).value,
              hoverX: _hoverX,
              bucketWidth: bucketWidth,
            ),
            size: Size(constraints.maxWidth, constraints.maxHeight),
          ),
        );
      },
    );
  }

  BucketWithSpikes? _nearestBucket(
    double? hoverX,
    Size size,
    HeartRateChartStyle s,
    HeartRateChartConfig c,
  ) {
    if (hoverX == null || widget.buckets.isEmpty) return null;
    final xs = widget.buckets
        .map((b) => MapEntry(
            b, _xForGlobal(b.bucket.time, size, s.padding, _start, _end)))
        .toList()
      ..sort((a, b) =>
          (a.value - hoverX).abs().compareTo((b.value - hoverX).abs()));
    return xs.first.key;
  }
}

class _HeartChartPainter extends CustomPainter {
  _HeartChartPainter({
    required this.buckets,
    required this.start,
    required this.end,
    required this.config,
    required this.style,
    required this.gridColor,
    required this.barColor,
    required this.spikeColor,
    required this.tooltipBg,
    required this.tooltipBorder,
    required this.tooltipTextStyle,
    required this.axisLabelStyle,
    required this.progress,
    required this.hoverX,
    required this.bucketWidth,
  });

  final List<BucketWithSpikes> buckets;
  final DateTime start;
  final DateTime end;
  final HeartRateChartConfig config;
  final HeartRateChartStyle style;

  final Color gridColor;
  final Color barColor;
  final Color spikeColor;
  final Color tooltipBg;
  final Color tooltipBorder;
  final TextStyle tooltipTextStyle;
  final TextStyle axisLabelStyle;

  final double progress; // 0..1
  final double? hoverX;
  final double bucketWidth;

  double _xLocal(DateTime t, Size size) =>
      _xForGlobal(t, size, style.padding, start, end);
  double _yLocal(num v, Size size) =>
      _yForGlobal(v, size, style.padding, config.minY, config.maxY);

  @override
  void paint(Canvas canvas, Size size) {
    // background
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.transparent);

    if (config.showGridY || config.showGridX) _drawGrid(canvas, size);
    _drawBars(canvas, size);
    _drawSpikes(canvas, size);
    _drawAxisLabels(canvas, size);
    _drawHover(canvas, size);
  }

  void _drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Y grid (ticks)
    if (config.showGridY) {
      final ticks = config.yTicks ?? [config.minY, 100, config.maxY];
      for (final v in ticks) {
        final y = _yLocal(v, size);
        final w = (v == 100) ? 1.2 : 1.0;
        canvas.drawLine(
            Offset(style.padding.left, y),
            Offset(size.width - style.padding.right, y),
            paint..strokeWidth = w);
      }
    }

    // X grid (hours)
    if (config.showGridX) {
      for (final h in config.xHourTicks) {
        final t = DateTime(start.year, start.month, start.day, h.clamp(0, 24));
        final x = _xLocal(t, size);
        final p = Paint()
          ..color =
              gridColor.withValues(alpha: (h == 0 || h == 24) ? 0.6 : 0.35)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(x, style.padding.top),
            Offset(x, size.height - style.padding.bottom), p);
      }
    }
  }

  void _drawBars(Canvas canvas, Size size) {
    final paint = Paint()..color = barColor;
    for (final b in buckets) {
      final x = _xLocal(b.bucket.time, size);
      final yMin = _yLocal(b.bucket.maxBpm * progress, size);
      final yMax = _yLocal(b.bucket.minBpm * progress, size);

      final rect = Rect.fromLTRB(
        x,
        yMin,
        x + bucketWidth,
        yMax,
      );

      final rr =
          RRect.fromRectAndRadius(rect, Radius.circular(style.barRadius));
      canvas.drawRRect(rr, paint);

      if (config.showMedianLine && b.bucket.medianBpm != null) {
        final yMed = _yLocal(b.bucket.medianBpm! * progress, size);
        final line = Paint()
          ..color = Colors.white
          ..strokeWidth = 1.2;
        canvas.drawLine(
            Offset(x + 1.5, yMed), Offset(x + bucketWidth - 1.5, yMed), line);
      }
    }
  }

  void _drawSpikes(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;
    final paint = Paint()..color = spikeColor;
    for (var bucket in buckets) {
      for (final s in bucket.spikes) {
        final x = _xForGlobal(s.time, size, style.padding, start, end) +
            bucketWidth / 2;
        final y = _yLocal(s.bpm * progress, size);
        canvas.drawCircle(Offset(x, y), style.spikeRadius, paint);
      }
    }
  }

  void _drawAxisLabels(Canvas canvas, Size size) {
    // Y labels (unchanged)
    final ticks = config.yTicks ?? [config.minY, 100, config.maxY];
    for (final v in ticks) {
      final label = (config.yLabelFormatter?.call(v)) ?? v.toString();
      final tp = TextPainter(
        text: TextSpan(text: label, style: axisLabelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final y = _yLocal(v, size) - tp.height / 2;
      tp.paint(canvas, Offset(style.padding.left - tp.width - 6, y));
    }

    // X labels — use new formatter
    for (final hour in config.xHourTicks.where((h) => h != 24)) {
      final time = DateTime(start.year, start.month, start.day, hour);
      final label = config.xTimeLabelFormatter?.call(time) ??
          '${time.hour.toString().padLeft(2, '0')}:00';
      final tp = TextPainter(
        text: TextSpan(text: label, style: axisLabelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = _xLocal(time, size) - tp.width / 2;
      tp.paint(canvas, Offset(x, size.height - style.padding.bottom + 4));
    }
  }

  void _drawHover(Canvas canvas, Size size) {
    if (hoverX == null || buckets.isEmpty) return;

    // nearest bucket center
    final centers = buckets
        .map((b) => MapEntry(b, _xLocal(b.bucket.time, size) + bucketWidth / 2))
        .toList()
      ..sort((a, b) =>
          (a.value - hoverX!).abs().compareTo((b.value - hoverX!).abs()));

    final target = centers.first.key;
    final x = centers.first.value;

    // vertical guide
    final refPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.8)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(x, style.padding.top),
        Offset(x, size.height - style.padding.bottom), refPaint);

    final startT = target.bucket.time;
    final endT = startT.add(config.bucketDuration);

    final tooltipData = HeartRateTooltipData(
      start: startT,
      end: endT,
      minBpm: target.bucket.minBpm,
      maxBpm: target.bucket.maxBpm,
      medianBpm: target.bucket.medianBpm,
    );

    final text = config.tooltipFormatter?.call(tooltipData) ??
        '${target.bucket.minBpm}–${target.bucket.maxBpm} bpm\n'
            '${_hhmm(startT)} – ${_hhmm(endT)}';

    final tp = TextPainter(
      text: TextSpan(text: text, style: tooltipTextStyle),
      textDirection: TextDirection.ltr,
    )..layout();

    const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    final bubbleW = tp.width + padding.horizontal;
    final bubbleH = tp.height + padding.vertical;

    final bx = x - bubbleW / 2;
    final by = math.max(
        style.padding.top, _yLocal(target.bucket.maxBpm, size) - bubbleH - 6);

    final rect = Rect.fromLTWH(
      bx.clamp(style.padding.left, size.width - style.padding.right - bubbleW),
      by,
      bubbleW,
      bubbleH,
    );

    final bubble = RRect.fromRectAndRadius(rect, const Radius.circular(8));

    final bgPaint = Paint()
      ..color = tooltipBg
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawRRect(bubble, bgPaint);
    canvas.drawRRect(
        bubble,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = tooltipBorder);

    tp.paint(canvas, Offset(rect.left + padding.left, rect.top + padding.top));
  }

  @override
  bool shouldRepaint(covariant _HeartChartPainter old) {
    return old.buckets != buckets ||
        old.progress != progress ||
        old.hoverX != hoverX ||
        old.config.minY != config.minY ||
        old.config.maxY != config.maxY ||
        old.bucketWidth != bucketWidth ||
        old.barColor != barColor ||
        old.spikeColor != spikeColor ||
        old.style != style ||
        old.config != config;
  }
}

// ==== helpers ==============================================================

double _xForGlobal(
  DateTime t,
  Size size,
  EdgeInsets pad,
  DateTime start,
  DateTime end,
) {
  final total = end.difference(start).inMilliseconds.toDouble();
  final dx =
      (t.millisecondsSinceEpoch - start.millisecondsSinceEpoch).toDouble();
  final w = size.width - pad.left - pad.right;
  return pad.left + (dx / total) * w;
}

double _yForGlobal(
  num v,
  Size size,
  EdgeInsets pad,
  int minY,
  int maxY,
) {
  final h = size.height - pad.top - pad.bottom;
  final clamped = v.clamp(minY, maxY);
  return pad.top + (1 - (clamped - minY) / (maxY - minY)) * h;
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
