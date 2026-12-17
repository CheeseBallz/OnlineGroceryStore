import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:onlinegrocerystore/services/route_service.dart';

void main() {
  test(
    'uses the current HeiGIT ORS/Pelias endpoints and parses results',
    () async {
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
    },
  );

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

  test('keyless fallback uses OSRM and Nominatim and parses results', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.host == 'router.project-osrm.org') {
        expect(
          request.url.path,
          '/route/v1/driving/73.024694,33.713806;73.06,33.72',
        );
        expect(request.url.queryParameters['overview'], 'false');
        return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {'distance': 4500, 'duration': 900},
            ],
          }),
          200,
        );
      }
      if (request.url.host == 'nominatim.openstreetmap.org' &&
          request.url.path == '/reverse') {
        expect(request.url.queryParameters['format'], 'jsonv2');
        expect(request.url.queryParameters['lat'], '33.72');
        expect(request.url.queryParameters['lon'], '73.06');
        expect(request.url.queryParameters['accept-language'], 'en');
        return http.Response(
          jsonEncode({'display_name': 'Store Road, Lahore, Pakistan'}),
          200,
        );
      }
      return http.Response('not found', 404);
    });

    final service = OsmRouteService(client: client);
    final result = await service.resolveDestination(const LatLng(33.72, 73.06));

    expect(result.address, 'Store Road, Lahore, Pakistan');
    expect(result.distanceKm, 4.5);
    expect(result.durationMinutes, 15);
    expect(requests, hasLength(2));
  });

  test(
    'keyless fallback uses a coordinate label when reverse geocoding fails',
    () async {
      final client = MockClient((request) async {
        if (request.url.host == 'router.project-osrm.org') {
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {'distance': 4500, 'duration': 900},
              ],
            }),
            200,
          );
        }
        return http.Response('unavailable', 503);
      });

      final result = await OsmRouteService(client: client)
          .resolveDestination(const LatLng(33.72, 73.06));

      expect(result.distanceKm, 4.5);
      expect(result.address, 'Pinned location (33.72000, 73.06000)');
    },
  );

  test(
    'keyless fallback surfaces a friendly failure when OSRM fails',
    () async {
      var reverseCalled = false;
      final client = MockClient((request) async {
        if (request.url.host == 'nominatim.openstreetmap.org') {
          reverseCalled = true;
          return http.Response(jsonEncode({'display_name': 'Somewhere'}), 200);
        }
        return http.Response('fail', 500);
      });

      await expectLater(
        OsmRouteService(client: client)
            .resolveDestination(const LatLng(33.72, 73.06)),
        throwsA(
          isA<RouteFailure>().having(
            (failure) => failure.message,
            'message',
            contains('Could not calculate the delivery route'),
          ),
        ),
      );
      expect(reverseCalled, isFalse);
    },
  );

  group('place search', () {
    test('ORS Pelias search parses labels and coordinates', () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        return http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {'label': 'Packages Mall, Lahore'},
                'geometry': {
                  'coordinates': [74.36, 31.52],
                },
              },
              {
                'properties': {'label': 'Invalid coordinates'},
                'geometry': {
                  'coordinates': [74.36],
                },
              },
            ],
          }),
          200,
        );
      });

      final results = await OrsRouteService(
        client: client,
        apiKey: 'test-key',
      ).searchPlaces('  Packages Mall  ');

      expect(results, hasLength(1));
      expect(results.single.label, 'Packages Mall, Lahore');
      expect(results.single.point.latitude, 31.52);
      expect(results.single.point.longitude, 74.36);
      expect(requests, hasLength(1));
      expect(requests.single.host, 'api.heigit.org');
      expect(requests.single.path, '/pelias/v1/search');
      expect(requests.single.queryParameters['api_key'], 'test-key');
      expect(requests.single.queryParameters['text'], 'Packages Mall');
      expect(requests.single.queryParameters['size'], '5');
    });

    test('ORS search without an API key throws before requesting', () async {
      var called = false;
      final service = OrsRouteService(
        client: MockClient((_) async {
          called = true;
          return http.Response('[]', 200);
        }),
        apiKey: '',
      );

      await expectLater(
        service.searchPlaces('Lahore'),
        throwsA(isA<RouteFailure>()),
      );
      expect(called, isFalse);
    });

    test(
      'keyless Nominatim search parses display names and coordinates',
      () async {
        final requests = <Uri>[];
        final client = MockClient((request) async {
          requests.add(request.url);
          return http.Response(
            jsonEncode([
              {
                'display_name': 'Packages Mall, Lahore, Pakistan',
                'lat': '31.52',
                'lon': '74.36',
              },
              {
                'display_name': 'Missing coordinates',
                'lat': 'bad',
                'lon': '74',
              },
            ]),
            200,
          );
        });

        final results = await OsmRouteService(client: client)
            .searchPlaces('Packages Mall');

        expect(results, hasLength(1));
        expect(results.single.label, 'Packages Mall, Lahore, Pakistan');
        expect(results.single.point.latitude, 31.52);
        expect(results.single.point.longitude, 74.36);
        expect(requests.single.host, 'nominatim.openstreetmap.org');
        expect(requests.single.path, '/search');
        expect(requests.single.queryParameters['q'], 'Packages Mall');
        expect(requests.single.queryParameters['format'], 'jsonv2');
        expect(requests.single.queryParameters['limit'], '5');
      },
    );

    test('empty search does not make a network request', () async {
      var called = false;
      final service = OsmRouteService(
        client: MockClient((_) async {
          called = true;
          return http.Response('[]', 200);
        }),
      );

      expect(await service.searchPlaces('   '), isEmpty);
      expect(called, isFalse);
    });

    test('Nominatim failures become friendly route failures', () async {
      final service = OsmRouteService(
        client: MockClient((_) async => http.Response('unavailable', 503)),
      );

      await expectLater(
        service.searchPlaces('Lahore'),
        throwsA(
          isA<RouteFailure>().having(
            (failure) => failure.message,
            'message',
            contains('Could not search places'),
          ),
        ),
      );
    });
  });
}
