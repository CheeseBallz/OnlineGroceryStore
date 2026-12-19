/// Fixed store and API configuration.
///
/// The ORS key is intentionally supplied at build time:
///   flutter run --dart-define=ORS_API_KEY=your-key
/// It is never committed to source control.
class AppConfig {
  AppConfig._();

  /// 33°42'49.7"N, 73°01'28.9"E
  static const double storeLat = 33.713806;
  static const double storeLng = 73.024694;

  static const String orsApiKey = String.fromEnvironment('ORS_API_KEY');

  /// Deliveries beyond this road distance are rejected in the app, route
  /// services and Firestore order rules.
  static const double maxDeliveryRadiusKm = 20;

  static bool get hasOrsApiKey => orsApiKey.trim().isNotEmpty;
}
