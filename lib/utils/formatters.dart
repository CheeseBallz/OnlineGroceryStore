/// Small display helpers used by several screens.
String formatMoney(double value) => 'Rs. ${value.toStringAsFixed(2)}';

/// Shows whole numbers without decimals and fractional numbers with up to
/// two decimals, e.g. 2 => "2", 0.50 => "0.5".
String formatQuantity(double value) {
  if (value == value.roundToDouble()) {
    return value.toStringAsFixed(0);
  }
  var text = value.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

String formatDistance(double value) => '${formatQuantity(value)} km';

/// Compact duration for rider statistics, e.g. "24 min" or "1h 10m".
String formatDurationShort(Duration? value) {
  if (value == null) {
    return '—';
  }
  final minutes = value.inMinutes;
  if (minutes < 1) {
    return '<1 min';
  }
  if (minutes < 60) {
    return '$minutes min';
  }
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  return remainder == 0 ? '${hours}h' : '${hours}h ${remainder}m';
}

/// Friendly date and time, e.g. "17 Dec, 4:05 PM".
String formatDateTime(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.day} ${months[local.month - 1]}, $hour:$minute $period';
}
