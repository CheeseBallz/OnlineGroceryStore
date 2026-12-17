import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../services/route_service.dart';

/// Map pin picker. The route/distance is calculated only after the customer
/// confirms the pin, so a network failure cannot silently change the fee.
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.initialPoint});

  final LatLng? initialPoint;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const LatLng _storePoint = LatLng(
    AppConfig.storeLat,
    AppConfig.storeLng,
  );

  late LatLng _selected;
  bool _resolving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialPoint ?? _storePoint;
  }

  Future<void> _confirm() async {
    setState(() {
      _resolving = true;
      _error = null;
    });
    try {
      final location = await context
          .read<RouteService>()
          .resolveDestination(_selected);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(location);
    } on RouteFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = failure.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _resolving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose delivery location')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: _selected,
                      initialZoom: 14,
                      onTap: (_, point) {
                        setState(() {
                          _selected = point;
                          _error = null;
                        });
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName:
                            'com.example.onlinegrocerystore',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selected,
                            width: 52,
                            height: 52,
                            child: Icon(
                              Icons.location_on,
                              size: 52,
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                      ExpandableAttributionLayer(
                        expandedBuilder: (context) => const Text(
                          '© OpenStreetMap contributors',
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tap the map to place the delivery pin.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Card(
              margin: const EdgeInsets.all(12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Delivery pin',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_selected.latitude.toStringAsFixed(5)}, '
                      '${_selected.longitude.toStringAsFixed(5)}',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _resolving ? null : _confirm,
                      icon: _resolving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.route_outlined),
                      label: Text(
                        _resolving
                            ? 'Calculating road distance...'
                            : 'Use this location',
                      ),
                    ),
                    if (_error != null)
                      TextButton(
                        onPressed: _resolving ? null : _confirm,
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
