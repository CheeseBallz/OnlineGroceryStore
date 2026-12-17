import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Friendly failure raised when the current location cannot be read.
class LocationFailure implements Exception {
  const LocationFailure(this.message, {this.canOpenSettings = false});

  final String message;
  final bool canOpenSettings;

  @override
  String toString() => message;
}

/// Dependency inversion boundary for the device's current GPS location.
abstract class LocationService {
  Future<LatLng> getCurrentLocation();

  Future<void> openAppSettings();
}

/// Geolocator implementation with explicit service and permission checks.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LatLng> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw const LocationFailure(
          'Location services are turned off. Turn them on to use your '
          'current location.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const LocationFailure(
          'Location permission is needed to view your current location.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationFailure(
          'Location permission is blocked. Enable it in app settings to '
          'use your current location.',
          canOpenSettings: true,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw const LocationFailure(
        'Could not get your current location. Please retry.',
      );
    } catch (_) {
      throw const LocationFailure(
        'Could not get your current location. Please retry.',
      );
    }
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // The settings screen may be unavailable on some platforms.
    }
  }
}
