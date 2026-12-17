import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:onlinegrocerystore/services/route_service.dart';

void main() {
  test('uses the current HeiGIT ORS/Pelias endpoints and parses results', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.path == '/pelias/v1/reverse') {
        return http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {'label': 'Store Road, Lahore, Pakistan'},
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/openrouteservice/v2/directions/driving-car') {
        return http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {
                  'summary': {'distance': 4500, 'duration': 900},
                },
              },
            ],
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });

    final service = OrsRouteService(client: client, apiKey: 'test-key');
    final result = await service.resolveDestination(
      const LatLng(33.72, 73.06),
    );

    expect(result.address, 'Store Road, Lahore, Pakistan');
    expect(result.distanceKm, 4.5);
    expect(result.durationMinutes, 15);
    expect(requests, hasLength(2));

    final reverse = requests[0];
    expect(reverse.host, 'api.heigit.org');
    expect(reverse.path, '/pelias/v1/reverse');
    expect(reverse.queryParameters['api_key'], 'test-key');
    expect(reverse.queryParameters['point.lat'], '33.72');
    expect(reverse.queryParameters['point.lon'], '73.06');

    final directions = requests[1];
    expect(directions.host, 'api.heigit.org');
    expect(directions.path, '/openrouteservice/v2/directions/driving-car');
    expect(directions.queryParameters['api_key'], 'test-key');
    expect(directions.queryParameters['start'], '73.024694,33.713806');
    expect(directions.queryParameters['end'], '73.06,33.72');
  });

  test('missing key blocks routing before making a request', () async {
    var called = false;
    final service = OrsRouteService(
      client: MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      }),
      apiKey: '  ',
    );

    await expectLater(
      service.resolveDestination(const LatLng(33.72, 73.06)),
      throwsA(isA<RouteFailure>()),
    );
    expect(called, isFalse);
  });

  test('non-200 reverse geocode response becomes a friendly failure', () async {
    final service = OrsRouteService(
      client: MockClient((_) async => http.Response('gone', 410)),
      apiKey: 'test-key',
    );

    await expectLater(
      service.reverseGeocode(const LatLng(33.72, 73.06)),
      throwsA(
        isA<RouteFailure>().having(
          (failure) => failure.message,
          'message',
          contains('Could not find an address'),
        ),
      ),
    );
  });
}
