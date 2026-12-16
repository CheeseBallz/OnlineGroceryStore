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
