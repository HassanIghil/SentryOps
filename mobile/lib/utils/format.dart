/// Human-friendly byte formatting for the SentryOps UI.
library;

const _units = [
  (1.0, 'B'),
  (1024.0, 'KB'),
  (1024 * 1024.0, 'MB'),
  (1024 * 1024 * 1024.0, 'GB'),
  (1024 * 1024 * 1024 * 1024.0, 'TB'),
  (1024 * 1024 * 1024 * 1024 * 1024.0, 'PB'),
];

/// Returns the (divisor, unit label) that keeps the value in a readable range
/// (>= 1 in the selected unit).
(double, String) pickBytesUnit(double bytes) {
  var divisor = 1.0;
  var label = 'B';
  for (final (size, unit) in _units) {
    if (bytes >= size) {
      divisor = size;
      label = unit;
    }
  }
  return (divisor, label);
}

/// Formats [bytes] with a sensible unit (B/KB/MB/GB/TB/PB).
String formatBytes(num bytes, {int decimals = 1}) {
  final value = bytes.toDouble();
  final (divisor, label) = pickBytesUnit(value);
  final amount = value / divisor;
  final text =
      amount == amount.roundToDouble()
          ? amount.toStringAsFixed(0)
          : amount.toStringAsFixed(decimals);
  return '$text$label';
}
