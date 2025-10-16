import 'package:flutter/foundation.dart';

/// A heart-rate bucket representing a time range (e.g., one hour)
@immutable
class HeartRateBucket {
  final DateTime time;   // bucket start time
  final int minBpm;      // min within bucket
  final int maxBpm;      // max within bucket
  final int? medianBpm;  // optional median/avg

  const HeartRateBucket({
    required this.time,
    required this.minBpm,
    required this.maxBpm,
    this.medianBpm,
  });
}

/// A spike/outlier point inside a bucket
@immutable
class HeartSpike {
  final DateTime time; // exact time of spike (within bucket)
  final int bpm;
  const HeartSpike(this.time, this.bpm);
}

@immutable
class BucketWithSpikes {
  final HeartRateBucket bucket;
  final List<HeartSpike> spikes;
  const BucketWithSpikes(this.bucket, this.spikes);
}

/// Convenience extension
extension StartOfDayExt on DateTime {
  DateTime get startOfDay => DateTime(year, month, day);
}
