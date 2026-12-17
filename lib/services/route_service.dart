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

/// Dependency inversion boundary for ORS directions and reverse geocoding.
abstract class RouteService {
  Future<DeliveryLocation> resolveDestination(LatLng destination);

  Future<String> reverseGeocode(LatLng point);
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

  @override
  Future<DeliveryLocation> resolveDestination(LatLng destination) async {
    if (!_hasApiKey) {
      throw const RouteFailure(
        'Map routing is not configured. Add ORS_API_KEY with --dart-define.',
      );
    }

    final address = await reverseGeocode(destination);
    final uri = Uri.https(
      _apiHost,
      '/openrouteservice/v2/directions/driving-car',
      {
        'api_key': _apiKey,
        'start': '${storePoint.longitude},${storePoint.latitude}',
        'end': '${destination.longitude},${destination.latitude}',
      },
    );

    try {
      final response = await _client.get(uri).timeout(
        const Duration(seconds: 20),
      );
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
      final distanceMeters = (summary['distance'] as num?)?.toDouble();
      final durationSeconds = (summary['duration'] as num?)?.toDouble();
      if (distanceMeters == null || distanceMeters <= 0) {
        throw const RouteFailure(
          'No driving route was found to this location.',
        );
      }
      return DeliveryLocation(
        point: destination,
        address: address,
        distanceKm: distanceMeters / 1000,
        durationMinutes: durationSeconds == null
            ? null
            : durationSeconds / 60,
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
      'api_key': _apiKey,
      'point.lat': point.latitude.toString(),
      'point.lon': point.longitude.toString(),
      'size': '1',
    });

    try {
      final response = await _client.get(uri).timeout(
        const Duration(seconds: 20),
      );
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
}
