## 1.1.1
- Added `xTimeLabelFormatter` to `HeartRateChartConfig`.
  - Allows full control over X-axis time label formatting using a `DateTime` formatter.
  - Default format remains `"02:00"`.
  - Backward compatible: falls back to `xHourLabelFormatter` if not provided.
- Example usage:
  ```dart
  HeartRateChartConfig(
    xTimeLabelFormatter: (t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
  )
## 1.0.0
- Stable 1.0 release.
  - Customizable style & config
  - Health adapter (std-dev & IQR), spike-time preserved
  - Interval presets & includeSpikesInBars switch

## 0.1.0
- Initial release with customizable style & config.
