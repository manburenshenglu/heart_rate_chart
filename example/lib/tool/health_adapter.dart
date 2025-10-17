// Optional adapter for `package:health`
// Place health dependency in your app:  flutter pub add health
// Note: The main package does NOT depend on `health`. This file lives in `lib/extra/`
// and is excluded from this package's analyzer to keep core deps minimal.

import 'dart:math' as math;

import 'package:health/health.dart';
import 'package:heart_rate_chart/heart_rate_chart.dart';

/// Utility: Converts health plugin(https://pub.dev/packages/health) data [HealthDataPoint] into a list of [BucketWithSpikes]
/// that can be used directly by [HeartRateChart].
/// - [samples]: List of HealthDataPoint (must have type == HEART_RATE, unit in bpm)
/// - [interval]: Bucket duration (default: 60 minutes)
/// - [k]: Outlier sensitivity factor (the smaller, the more sensitive; default: 3)
List<BucketWithSpikes> toBucketsWithSpikes(
  List<HealthDataPoint> samples, {
  Duration interval = const Duration(minutes: 60),
  double k = 3, // 控制离群点敏感度 (越小越敏感)
  bool includeSpikesInBars = false,
}) {
  if (samples.isEmpty) return [];

  // 只取心率类型并按时间排序
  samples = samples.where((s) => s.type == HealthDataType.HEART_RATE).toList()
    ..sort((a, b) => a.dateFrom.compareTo(b.dateFrom));

  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);

  // 分桶（聚合）
  final Map<DateTime, List<HealthDataPoint>> grouped = {};
  for (var s in samples) {
    final diff = s.dateFrom.difference(startOfDay).inMinutes;
    final bucketIndex = diff ~/ interval.inMinutes;
    final bucketStart =
        startOfDay.add(Duration(minutes: bucketIndex * interval.inMinutes));
    grouped.putIfAbsent(bucketStart, () => []).add(s);
  }

  final List<BucketWithSpikes> out = [];

  for (final e in grouped.entries) {
    // 提取并排序数值
    final values = e.value
        .map((s) => (s.value as NumericHealthValue).numericValue?.toDouble())
        .whereType<double>()
        .map((v) => v.round())
        .toList()
      ..sort();

    if (values.isEmpty) continue;

    final min = values.first;
    final max = values.last;
    final median = values[values.length ~/ 2];

    // 平均值和标准差
    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance =
        values.map((v) => math.pow(v - mean, 2)).reduce((a, b) => a + b) /
            values.length;
    final std = math.sqrt(variance);

    // 找离群点（>|x-mean| > k*std）
    final spikes = e.value
        .where((s) {
          final v = (s.value as NumericHealthValue).numericValue?.toDouble();
          if (v == null) return false;
          return (v - mean).abs() > k * std;
        })
        .map((s) => HeartSpike(s.dateFrom,
            ((s.value as NumericHealthValue).numericValue ?? 0).round()))
        .toList();

    // 去掉离群点后再算 min/max
    final normalValues =
        values.where((v) => (v - mean).abs() <= k * std).toList()..sort();
    final useVals =
        includeSpikesInBars || normalValues.isEmpty ? values : normalValues;
    final bucket = HeartRateBucket(
      time: e.key,
      minBpm: useVals.first,
      maxBpm: useVals.last,
      medianBpm: median,
    );

    out.add(BucketWithSpikes(bucket, spikes));
  }

  out.sort((a, b) => a.bucket.time.compareTo(b.bucket.time));
  return out;
}

/// 使用 IQR（四分位距）检测离群点的聚合版本：
/// - IQR = Q3 - Q1（Q1 为下四分位数，Q3 为上四分位数）
/// - v < Q1 - iqrK*IQR 或 v > Q3 + iqrK*IQR 视为离群点（默认 iqrK=1.5）
List<BucketWithSpikes> toBucketsWithSpikesIQR(
  List<HealthDataPoint> samples, {
  Duration interval = const Duration(minutes: 60),
  double iqrK = 1.5,
  bool includeSpikesInBars = false,
}) {
  if (samples.isEmpty) return [];

  // 只取心率类型并按时间排序
  samples = samples.where((s) => s.type == HealthDataType.HEART_RATE).toList()
    ..sort((a, b) => a.dateFrom.compareTo(b.dateFrom));

  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);

  // 分桶（聚合）
  final Map<DateTime, List<int>> grouped = {};
  for (var s in samples) {
    final v = (s.value as NumericHealthValue).numericValue?.toDouble();
    if (v == null) continue;
    final diff = s.dateFrom.difference(startOfDay).inMinutes;
    final bucketIndex = diff ~/ interval.inMinutes;
    final bucketStart =
        startOfDay.add(Duration(minutes: bucketIndex * interval.inMinutes));
    grouped.putIfAbsent(bucketStart, () => []).add(v.round());
  }

  final List<BucketWithSpikes> out = [];

  for (final e in grouped.entries) {
    final vals = List<int>.from(e.value)..sort();
    if (vals.isEmpty) continue;

    // 计算 Q1/Q3（Tukey 方法：对中位数两侧各自取中位数）
    double _median(List<int> xs) {
      final n = xs.length;
      if (n == 0) return double.nan;
      if (n % 2 == 1) return xs[n ~/ 2].toDouble();
      return (xs[n ~/ 2 - 1].toDouble() + xs[n ~/ 2].toDouble()) / 2.0;
    }

    List<int> _lower(List<int> xs) {
      final n = xs.length;
      final mid = n ~/ 2; // 使用 ~/ 表示取整除法
      if (n % 2 == 1) {
        return xs.sublist(0, mid); // 不含中位数
      } else {
        return xs.sublist(0, mid);
      }
    }

    List<int> _upper(List<int> xs) {
      final n = xs.length;
      final mid = n ~/ 2;
      if (n % 2 == 1) {
        return xs.sublist(mid + 1); // 不含中位数
      } else {
        return xs.sublist(mid);
      }
    }

    final q1 = _median(_lower(vals));
    final q3 = _median(_upper(vals));
    final iqr = (q3 - q1).abs();

    // 当样本过少或 IQR=0 时，不做离群判定
    final lowerFence = iqr.isFinite && iqr > 0 ? (q1 - iqrK * iqr) : -1e9;
    final upperFence = iqr.isFinite && iqr > 0 ? (q3 + iqrK * iqr) : 1e9;

    final spikesVals = <int>[];
    final normals = <int>[];
    for (final v in vals) {
      if (v < lowerFence || v > upperFence) {
        spikesVals.add(v);
      } else {
        normals.add(v);
      }
    }

    final useVals = includeSpikesInBars || normals.isEmpty ? vals : normals;
    final minVal = useVals.first;
    final maxVal = useVals.last;
    final med = _median(vals).round();

    // 还原尖峰为 HeartSpike：用原始采样时间
    final spikes = <HeartSpike>[];
    for (final s in samples.where((s) {
      final v = (s.value as NumericHealthValue).numericValue?.toDouble();
      if (v == null) return false;
      // 属于当前桶？
      final diff = s.dateFrom.difference(startOfDay).inMinutes;
      final idx = diff ~/ interval.inMinutes;
      final st = startOfDay.add(Duration(minutes: idx * interval.inMinutes));
      if (st != e.key) return false;
      // IQR 判定
      return v < lowerFence || v > upperFence;
    })) {
      final v = (s.value as NumericHealthValue).numericValue ?? 0;
      spikes.add(HeartSpike(s.dateFrom, v.round()));
    }

    out.add(BucketWithSpikes(
      HeartRateBucket(
          time: e.key, minBpm: minVal, maxBpm: maxVal, medianBpm: med),
      spikes,
    ));
  }

  out.sort((a, b) => a.bucket.time.compareTo(b.bucket.time));
  return out;
}

/// ======== Interval Presets (Std-Dev) ========
List<BucketWithSpikes> toBuckets5Min(List<HealthDataPoint> samples,
        {double k = 3, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikes(samples,
        interval: const Duration(minutes: 5),
        k: k,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets15Min(List<HealthDataPoint> samples,
        {double k = 3, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikes(samples,
        interval: const Duration(minutes: 15),
        k: k,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets30Min(List<HealthDataPoint> samples,
        {double k = 3, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikes(samples,
        interval: const Duration(minutes: 30),
        k: k,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets60Min(List<HealthDataPoint> samples,
        {double k = 3, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikes(samples,
        interval: const Duration(minutes: 60),
        k: k,
        includeSpikesInBars: includeSpikesInBars);

/// ======== Interval Presets (IQR) ========
List<BucketWithSpikes> toBuckets5MinIQR(List<HealthDataPoint> samples,
        {double iqrK = 1.5, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikesIQR(samples,
        interval: const Duration(minutes: 5),
        iqrK: iqrK,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets15MinIQR(List<HealthDataPoint> samples,
        {double iqrK = 1.5, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikesIQR(samples,
        interval: const Duration(minutes: 15),
        iqrK: iqrK,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets30MinIQR(List<HealthDataPoint> samples,
        {double iqrK = 1.5, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikesIQR(samples,
        interval: const Duration(minutes: 30),
        iqrK: iqrK,
        includeSpikesInBars: includeSpikesInBars);

List<BucketWithSpikes> toBuckets60MinIQR(List<HealthDataPoint> samples,
        {double iqrK = 1.5, bool includeSpikesInBars = false}) =>
    toBucketsWithSpikesIQR(samples,
        interval: const Duration(minutes: 60),
        iqrK: iqrK,
        includeSpikesInBars: includeSpikesInBars);
