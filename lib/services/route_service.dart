import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../config/app_config.dart';

/// Friendly failure raised by a [RouteService].
class RouteFailure implements Exception {
  const RouteFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A route result and the address selected on the map.
class DeliveryLocation {
  const DeliveryLocation({
    required this.point,
    required this.address,
    required this.distanceKm,
    this.durationMinutes,
  });

  final LatLng point;
  final String address;
  final double distanceKm;
  final double? durationMinutes;
}

/// One place suggestion returned by a map search.
class PlaceSuggestion {
  const PlaceSuggestion({required this.label, required this.point});

  final String label;
  final LatLng point;
}

/// Dependency inversion boundary for ORS directions, reverse geocoding and
/// place search.
abstract class RouteService {
  Future<DeliveryLocation> resolveDestination(LatLng destination);

  Future<String> reverseGeocode(LatLng point);

  Future<List<PlaceSuggestion>> searchPlaces(String query) async =>
      const <PlaceSuggestion>[];
}

/// OpenRouteService implementation. A route failure is surfaced to the
/// checkout screen so the customer can retry; the fee is never silently
/// changed.
class OrsRouteService implements RouteService {
  OrsRouteService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? AppConfig.orsApiKey;

  final http.Client _client;
  final String _apiKey;

  static const String _apiHost = 'api.heigit.org';
  static const LatLng storePoint = LatLng(
    AppConfig.storeLat,
    AppConfig.storeLng,
  );

  bool get _hasApiKey => _apiKey.trim().isNotEmpty;

  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${_apiKey.trim()}',
    'Accept': 'application/json',
  };

  void _checkDeliveryRadius(double distanceKm) {
    if (!distanceKm.isFinite ||
        distanceKm > AppConfig.maxDeliveryRadiusKm) {
      throw RouteFailure(
        'This location is outside our '
        '${AppConfig.maxDeliveryRadiusKm.toStringAsFixed(0)} km delivery area.',
      );
    }
  }

  @override
  Future<DeliveryLocation> resolveDestination(LatLng destination) async {
    if (!_hasApiKey) {
      throw const RouteFailure(
        'Map routing is not configured. Add ORS_API_KEY with --dart-define.',
      );
    }

    final uri = Uri.https(
      _apiHost,
      '/openrouteservice/v2/directions/driving-car',
      {
        'start': '${storePoint.longitude},${storePoint.latitude}',
        'end': '${destination.longitude},${destination.latitude}',
      },
    );

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not calculate the delivery route. Please retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not calculate the delivery route. Please retry.',
        );
      }
      final features = decoded['features'];
      if (features is! List || features.isEmpty) {
        throw const RouteFailure(
          'No driving route was found to this location.',
        );
      }
      final feature = features.first;
      if (feature is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not read the delivery route. Please retry.',
        );
      }
      final properties = feature['properties'];
      final summary = properties is Map<String, dynamic>
          ? properties['summary']
          : null;
      if (summary is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not read the delivery distance. Please retry.',
        );
      }
      final rawDistance = summary['distance'];
      final rawDuration = summary['duration'];
      final distanceMeters = rawDistance is num && rawDistance.isFinite
          ? rawDistance.toDouble()
          : null;
      final durationSeconds = rawDuration is num && rawDuration.isFinite
          ? rawDuration.toDouble()
          : null;
      if (distanceMeters == null || distanceMeters <= 0) {
        throw const RouteFailure(
          'No driving route was found to this location.',
        );
      }
      final distanceKm = distanceMeters / 1000;
      _checkDeliveryRadius(distanceKm);
      final address = await reverseGeocode(destination);
      return DeliveryLocation(
        point: destination,
        address: address,
        distanceKm: distanceKm,
        durationMinutes: durationSeconds == null ? null : durationSeconds / 60,
      );
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not reach the routing service. Check your connection and retry.',
      );
    }
  }

  @override
  Future<String> reverseGeocode(LatLng point) async {
    if (!_hasApiKey) {
      throw const RouteFailure(
        'Map search is not configured. Add ORS_API_KEY with --dart-define.',
      );
    }

    final uri = Uri.https(_apiHost, '/pelias/v1/reverse', {
      'point.lat': point.latitude.toString(),
      'point.lon': point.longitude.toString(),
      'size': '1',
    });

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not find an address for this pin. Move the pin and retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not read the address. Move the pin and retry.',
        );
      }
      final features = decoded['features'];
      if (features is! List || features.isEmpty) {
        throw const RouteFailure(
          'No address was found for this pin. Move the pin and retry.',
        );
      }
      final feature = features.first;
      final properties = feature is Map<String, dynamic>
          ? feature['properties']
          : null;
      final label = properties is Map<String, dynamic>
          ? properties['label'] as String?
          : null;
      if (label == null || label.trim().isEmpty) {
        throw const RouteFailure(
          'No address was found for this pin. Move the pin and retry.',
        );
      }
      return label;
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not reach the address service. Check your connection and retry.',
      );
    }
  }

  @override
  Future<List<PlaceSuggestion>> searchPlaces(String query) async {
    final text = query.trim();
    if (text.isEmpty) {
      return const <PlaceSuggestion>[];
    }
    if (!_hasApiKey) {
      throw const RouteFailure(
        'Map search is not configured. Add ORS_API_KEY with --dart-define.',
      );
    }

    final uri = Uri.https(_apiHost, '/pelias/v1/search', {
      'text': text,
      'size': '5',
    });

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not search places. Check your connection and retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const RouteFailure('Could not read place results. Please retry.');
      }
      final features = decoded['features'];
      if (features is! List) {
        return const <PlaceSuggestion>[];
      }
      final results = <PlaceSuggestion>[];
      for (final feature in features) {
        if (feature is! Map<String, dynamic>) {
          continue;
        }
        final properties = feature['properties'];
        final geometry = feature['geometry'];
        final label = properties is Map<String, dynamic>
            ? properties['label'] as String?
            : null;
        final coordinates = geometry is Map<String, dynamic>
            ? geometry['coordinates']
            : null;
        if (label == null ||
            label.trim().isEmpty ||
            coordinates is! List ||
            coordinates.length < 2) {
          continue;
        }
        final rawLongitude = coordinates[0];
        final rawLatitude = coordinates[1];
        final longitude = rawLongitude is num && rawLongitude.isFinite
            ? rawLongitude.toDouble()
            : null;
        final latitude = rawLatitude is num && rawLatitude.isFinite
            ? rawLatitude.toDouble()
            : null;
        if (latitude == null || longitude == null) {
          continue;
        }
        results.add(
          PlaceSuggestion(
            label: label.trim(),
            point: LatLng(latitude, longitude),
          ),
        );
      }
      return results;
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not search places. Check your connection and retry.',
      );
    }
  }
}

/// Keyless OpenStreetMap fallback used when no ORS key is configured.
///
/// It uses the public OSRM demo server for driving distance/duration and
/// Nominatim for reverse geocoding, so release builds work without build-time
/// secrets. If reverse geocoding fails, a coordinate label is returned so the
/// customer still has a meaningful pinned address at checkout.
class OsmRouteService implements RouteService {
  OsmRouteService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _osrmHost = 'router.project-osrm.org';
  static const String _nominatimHost = 'nominatim.openstreetmap.org';
  static const String _userAgent =
      'GroceryStore/1.0 (com.example.onlinegrocerystore)';
  static const Map<String, String> _headers = {
    'User-Agent': _userAgent,
    'Accept': 'application/json',
  };
  static const LatLng storePoint = LatLng(
    AppConfig.storeLat,
    AppConfig.storeLng,
  );

  @override
  Future<DeliveryLocation> resolveDestination(LatLng destination) async {
    final route = await _drivingRoute(destination);
    if (!route.distanceKm.isFinite ||
        route.distanceKm > AppConfig.maxDeliveryRadiusKm) {
      throw RouteFailure(
        'This location is outside our '
        '${AppConfig.maxDeliveryRadiusKm.toStringAsFixed(0)} km delivery area.',
      );
    }
    var address = '';
    try {
      address = await reverseGeocode(destination);
    } on RouteFailure {
      address = '';
    }
    if (address.trim().isEmpty) {
      address =
          'Pinned location (${destination.latitude.toStringAsFixed(5)}, '
          '${destination.longitude.toStringAsFixed(5)})';
    }
    return DeliveryLocation(
      point: destination,
      address: address,
      distanceKm: route.distanceKm,
      durationMinutes: route.durationMinutes,
    );
  }

  Future<({double distanceKm, double? durationMinutes})> _drivingRoute(
    LatLng destination,
  ) async {
    final coordinates =
        '${storePoint.longitude},${storePoint.latitude};'
        '${destination.longitude},${destination.latitude}';
    final uri = Uri.https(_osrmHost, '/route/v1/driving/$coordinates', {
      'overview': 'false',
    });

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not calculate the delivery route. Please retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not calculate the delivery route. Please retry.',
        );
      }
      final routes = decoded['routes'];
      if (routes is! List || routes.isEmpty) {
        throw const RouteFailure(
          'No driving route was found to this location.',
        );
      }
      final route = routes.first;
      if (route is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not read the delivery route. Please retry.',
        );
      }
      final rawDistance = route['distance'];
      final rawDuration = route['duration'];
      final distanceMeters = rawDistance is num && rawDistance.isFinite
          ? rawDistance.toDouble()
          : null;
      final durationSeconds = rawDuration is num && rawDuration.isFinite
          ? rawDuration.toDouble()
          : null;
      if (distanceMeters == null || distanceMeters <= 0) {
        throw const RouteFailure(
          'No driving route was found to this location.',
        );
      }
      return (
        distanceKm: distanceMeters / 1000,
        durationMinutes: durationSeconds == null ? null : durationSeconds / 60,
      );
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not reach the routing service. Check your connection and retry.',
      );
    }
  }

  @override
  Future<String> reverseGeocode(LatLng point) async {
    final uri = Uri.https(_nominatimHost, '/reverse', {
      'format': 'jsonv2',
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'accept-language': 'en',
    });

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not find an address for this pin. Move the pin and retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const RouteFailure(
          'Could not read the address. Move the pin and retry.',
        );
      }
      final label = decoded['display_name'];
      if (label is! String || label.trim().isEmpty) {
        throw const RouteFailure(
          'No address was found for this pin. Move the pin and retry.',
        );
      }
      return label.trim();
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not reach the address service. Check your connection and retry.',
      );
    }
  }

  @override
  Future<List<PlaceSuggestion>> searchPlaces(String query) async {
    final text = query.trim();
    if (text.isEmpty) {
      return const <PlaceSuggestion>[];
    }

    final uri = Uri.https(_nominatimHost, '/search', {
      'format': 'jsonv2',
      'q': text,
      'limit': '5',
      'accept-language': 'en',
    });

    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const RouteFailure(
          'Could not search places. Check your connection and retry.',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw const RouteFailure('Could not read place results. Please retry.');
      }
      final results = <PlaceSuggestion>[];
      for (final entry in decoded) {
        if (entry is! Map<String, dynamic>) {
          continue;
        }
        final label = entry['display_name'];
        final latitude = double.tryParse(entry['lat']?.toString() ?? '');
        final longitude = double.tryParse(entry['lon']?.toString() ?? '');
        if (label is! String ||
            label.trim().isEmpty ||
            latitude == null ||
            longitude == null) {
          continue;
        }
        results.add(
          PlaceSuggestion(
            label: label.trim(),
            point: LatLng(latitude, longitude),
          ),
        );
      }
      return results;
    } on RouteFailure {
      rethrow;
    } catch (_) {
      throw const RouteFailure(
        'Could not search places. Check your connection and retry.',
      );
    }
  }
}
