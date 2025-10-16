# heart_rate_chart（中文）

一个轻量级的 Flutter 心率范围图组件，可显示**每小时区间柱状图**、**尖峰点**和**悬浮提示气泡**。  
支持丰富的样式和行为自定义，适合健康数据可视化。

> 使用提示：本组件可**直接适配 `health` 插件**（`package:health`）获取的心率数据。文末提供示例代码，帮助你把原始心率采样转换成本组件的 `BucketWithSpikes` 结构。

![预览图](screenshots/preview.jpg)

---

## 🚀 安装
```bash
flutter pub add heart_rate_chart
```

---

## 🧠 快速上手
```dart
SizedBox(
  height: 260,
  child: HeartRateChart(
    buckets: yourData,
    range: DateTimeRange(start: start, end: end),
    style: const HeartRateChartStyle(barWidthFactor: 0.55),
    config: const HeartRateChartConfig(minY: 40, maxY: 200),
  ),
)
```

---

## 🩺 数据模型
- `HeartRateBucket(time, minBpm, maxBpm, medianBpm?)`：一个时间桶（如 1 小时）的最小/最大/中位心率。
- `HeartSpike(time, bpm)`：桶内的异常/尖峰点。
- `BucketWithSpikes(bucket, spikes)`：某个桶及其尖峰点的集合。

---

## 🎨 自定义样式（`HeartRateChartStyle`）
- 颜色：`gridColor / barColor / spikeColor / tooltipBg / tooltipBorder`
- 文案样式：`tooltipTextStyle / axisLabelStyle`
- 几何：`barRadius / barWidthFactor / spikeRadius`
- 内边距：`padding`

## ⚙️ 行为配置（`HeartRateChartConfig`）
- 动画：`animate / animationDuration / animationCurve`
- 轴域&刻度：`minY / maxY / yTicks / xHourTicks`
- 文案格式化：`yLabelFormatter / xHourLabelFormatter / tooltipFormatter`
- 渲染开关：`showMedianLine / showGridY / showGridX`
- 时间桶：`bucketDuration`（默认 1 小时）

## 🧩 交互回调
- `onTapBucket(HeartRateBucket)`：点击柱条
- `onHoverBucket(HeartRateBucket)`：悬浮（桌面/网页）

---

## 🛠️ 直接适配 `health` 插件的数据（示例）

> 说明：以下代码演示如何把 `package:health` 的心率采样（`HealthDataPoint`，`HealthDataType.HEART_RATE`）按小时聚合为最小/最大/中位数，并提取尖峰点，转换成本组件可用的数据结构。**本包不直接依赖 `health`**，你可以在自己的工程里粘贴此转换函数。

```dart
// 假设你已从 health 插件获取到一堆心率点：List<HealthDataPoint> points
// 下面将其转换为 HeartRateChart 所需的数据结构。
import 'package:health/health.dart';
import 'package:heart_rate_chart/heart_rate_chart.dart';

List<BucketWithSpikes> bucketsFromHealthPoints(
  List<HealthDataPoint> points, {
  Duration bucket = const Duration(hours: 1),
  int spikeDelta = 25, // 认为「尖峰」相对中位值的阈值（可调）
}) {
  if (points.isEmpty) return const [];

  // 仅保留心率类型 + 有效值
  final hr = points.where((p) =>
      p.type == HealthDataType.HEART_RATE &&
      p.value is NumericHealthValue &&
      (p.value as NumericHealthValue).numericValue != null).toList()
    ..sort((a, b) => a.dateFrom.compareTo(b.dateFrom));

  // 按桶聚合（基于 dateFrom）
  final Map<DateTime, List<int>> map = {};
  for (final p in hr) {
    final bpm = (p.value as NumericHealthValue).numericValue!.round();
    final t = p.dateFrom;
    final start = DateTime(t.year, t.month, t.day, t.hour); // 小时桶
    map.putIfAbsent(start, () => []).add(bpm);
  }

  final List<BucketWithSpikes> result = [];
  for (final entry in map.entries.toList()..sort((a,b) => a.key.compareTo(b.key))) {
    final values = entry.value..sort();
    final min = values.first;
    final max = values.last;
    final median = values.length.isOdd
        ? values[values.length ~/ 2]
        : ((values[values.length ~/ 2 - 1] + values[values.length ~/ 2]) ~/ 2);

    // 简单的尖峰检测：偏离中位值超过 spikeDelta 视为尖峰
    final spikes = <HeartSpike>[];
    for (final p in hr.where((p) =>
        p.dateFrom.year == entry.key.year &&
        p.dateFrom.month == entry.key.month &&
        p.dateFrom.day == entry.key.day &&
        p.dateFrom.hour == entry.key.hour)) {
      final v = (p.value as NumericHealthValue).numericValue!.round();
      if ((v - median).abs() >= spikeDelta) {
        spikes.add(HeartSpike(p.dateFrom, v));
      }
    }

    result.add(BucketWithSpikes(
      HeartRateBucket(time: entry.key, minBpm: min, maxBpm: max, medianBpm: median),
      spikes,
    ));
  }
  return result;
}
```

> 进阶：你可以将 `bucket` 改为 5/15 分钟，或者采用更复杂的离群点算法（如基于 IQR 或 z-score），再传入组件绘制。

---

## 💡 示例（整合）
```dart
final now = DateTime.now();
final dayStart = DateTime(now.year, now.month, now.day);
final data = bucketsFromHealthPoints(healthPoints);
return HeartRateChart(
  buckets: data,
  range: DateTimeRange(start: dayStart, end: dayStart.add(const Duration(days: 1))),
  style: const HeartRateChartStyle(
    tooltipBg: Colors.black87,
    tooltipTextStyle: TextStyle(color: Colors.white),
  ),
  config: const HeartRateChartConfig(minY: 40, maxY: 200, showMedianLine: true),
);
```

---

## 📖 许可证
MIT


### 📦 可选：IQR（四分位距）离群点检测版本
如果你更偏好对极端值更稳健的离群算法，可使用：
```dart
final buckets = toBucketsWithSpikesIQR(
  healthPoints,
  interval: const Duration(minutes: 60),
  iqrK: 1.5, // 调小更敏感；常见取值 1.5/3
);
```


> 注：`health_adapter.dart` 中两个方法都会**保留尖峰的原始采样时间**（`HealthDataPoint.dateFrom`），用于在图上更精确地显示尖峰位置。


### ⚖️ 是否将离群值纳入柱条范围
两个适配函数都新增了 `includeSpikesInBars`：
```dart
final buckets = toBucketsWithSpikes(
  samples,
  interval: const Duration(minutes: 15),
  k: 3,
  includeSpikesInBars: false, // 默认 false：排除离群值，避免柱条被尖峰拉伸
);
```
同理，`toBucketsWithSpikesIQR(...)` 也支持该参数。

### ⏱️ 便捷区间预设
无需自己传 `Duration`，可直接使用：
- `toBuckets5Min / 15Min / 30Min / 60Min`（均值±k*std）
- `toBuckets5MinIQR / 15MinIQR / 30MinIQR / 60MinIQR`（IQR）


---

### 📦 可选：无依赖版本（无需引入 `health` 插件）

如果你不想在项目中引入 `package:health`，可以使用**轻量 DTO**（仅包含采样时间和 bpm 值）来生成心率桶数据。  
函数逻辑与 `health_adapter.dart` 相同，只是输入类型简化为你自己的数据类。

```dart
class HrSample {
  final DateTime time;
  final num bpm;
  HrSample(this.time, this.bpm);
}

List<BucketWithSpikes> toBucketsFromSamples(
  List<HrSample> samples, {
  Duration interval = const Duration(minutes: 60),
  double iqrK = 1.5,
  bool includeSpikesInBars = false,
}) {
  if (samples.isEmpty) return [];
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);

  final grouped = <DateTime, List<int>>{};
  for (final s in samples) {
    final diff = s.time.difference(startOfDay).inMinutes;
    final idx = diff ~/ interval.inMinutes;
    final bucketStart = startOfDay.add(Duration(minutes: idx * interval.inMinutes));
    grouped.putIfAbsent(bucketStart, () => []).add(s.bpm.round());
  }

  List<BucketWithSpikes> out = [];
  for (final e in grouped.entries) {
    final vals = List<int>.from(e.value)..sort();
    if (vals.isEmpty) continue;

    num median(List<int> xs) =>
        xs.length.isOdd ? xs[xs.length ~/ 2] : ((xs[xs.length ~/ 2 - 1] + xs[xs.length ~/ 2]) / 2);
    List<int> lower(List<int> xs) => xs.sublist(0, xs.length ~/ 2);
    List<int> upper(List<int> xs) => xs.length.isOdd ? xs.sublist(xs.length ~/ 2 + 1) : xs.sublist(xs.length ~/ 2);

    final q1 = median(lower(vals));
    final q3 = median(upper(vals));
    final iqr = (q3 - q1).abs();
    final lowerFence = iqr > 0 ? (q1 - iqrK * iqr) : -1e9;
    final upperFence = iqr > 0 ? (q3 + iqrK * iqr) : 1e9;

    final normals = vals.where((v) => v >= lowerFence && v <= upperFence).toList()..sort();
    final useVals = includeSpikesInBars || normals.isEmpty ? vals : normals;

    final spikes = samples.where((s) {
      final diff = s.time.difference(startOfDay).inMinutes;
      final idx = diff ~/ interval.inMinutes;
      final st = startOfDay.add(Duration(minutes: idx * interval.inMinutes));
      if (st != e.key) return false;
      final v = s.bpm.toDouble();
      return v < lowerFence || v > upperFence;
    }).map((s) => HeartSpike(s.time, s.bpm.round())).toList();

    out.add(BucketWithSpikes(
      HeartRateBucket(
        time: e.key,
        minBpm: useVals.first,
        maxBpm: useVals.last,
        medianBpm: median(vals).round(),
      ),
      spikes,
    ));
  }

  out.sort((a, b) => a.bucket.time.compareTo(b.bucket.time));
  return out;
}
```

这样一来，你就可以：
- 在不依赖 `health` 插件的项目中使用；
- 或者先用 `HealthDataPoint` 自己映射成 `HrSample` 后再传入。
