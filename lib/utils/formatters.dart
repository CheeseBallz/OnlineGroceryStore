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

/// Formats a quantity together with its product unit without letting the
/// number and unit run together. Package-size units that start with a number
/// (e.g. "1 L pack", "500 g") are shown as an explicit multiplication:
/// "2 × 1 L pack". Word units stay natural: "2 kg".
String formatQuantityWithUnit(double quantity, String unit) {
  final count = formatQuantity(quantity);
  final cleanUnit = unit.trim();
  if (cleanUnit.isEmpty) {
    return count;
  }
  if (RegExp(r'^\d').hasMatch(cleanUnit)) {
    return '$count × $cleanUnit';
  }
  return '$count $cleanUnit';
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
