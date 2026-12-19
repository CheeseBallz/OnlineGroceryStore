import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

/// Compact non-interactive OpenStreetMap preview with the store pin and an
/// optional delivery pin. Falls back to a soft placeholder when no delivery
/// point is available.
class MiniMap extends StatelessWidget {
  const MiniMap({
    super.key,
    this.destination,
    this.height = 164,
    this.radius = 22,
    this.interactive = false,
    this.showLabels = true,
    this.placeholderLabel = 'Choose a delivery pin to preview the route',
  });

  final LatLng? destination;
  final double height;
  final double radius;
  final bool interactive;
  final bool showLabels;
  final String placeholderLabel;

  static const LatLng storePoint = LatLng(
    AppConfig.storeLat,
    AppConfig.storeLng,
  );

  /// Ignores null, non-finite, or default (0, 0) coordinates.
  bool _hasDestination(LatLng? point) {
    if (point == null) {
      return false;
    }
    if (!point.latitude.isFinite || !point.longitude.isFinite) {
      return false;
    }
    return point.latitude != 0 || point.longitude != 0;
  }

  @override
  Widget build(BuildContext context) {
    final dest = destination;
    if (!_hasDestination(dest)) {
      return _Placeholder(
        height: height,
        radius: radius,
        label: placeholderLabel,
      );
    }

    final target = dest!;
    final sameAsStore =
        (target.latitude - storePoint.latitude).abs() < 0.00001 &&
        (target.longitude - storePoint.longitude).abs() < 0.00001;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: target,
                initialZoom: 13,
                initialCameraFit: sameAsStore
                    ? null
                    : CameraFit.bounds(
                        bounds: LatLngBounds(storePoint, target),
                        padding: const EdgeInsets.all(42),
                        maxZoom: 15,
                      ),
                interactionOptions: InteractionOptions(
                  flags: interactive
                      ? InteractiveFlag.all & ~InteractiveFlag.rotate
                      : InteractiveFlag.none,
                ),
                backgroundColor: AppColors.mintLight,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.onlinegrocerystore',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: storePoint,
                      width: 36,
                      height: 36,
                      child: const _StoreMarker(),
                    ),
                    Marker(
                      point: target,
                      width: 42,
                      height: 46,
                      child: const _DestinationMarker(),
                    ),
                  ],
                ),
                ExpandableAttributionLayer(
                  expandedBuilder: (context) =>
                      const Text('© OpenStreetMap contributors'),
                ),
              ],
            ),
            if (showLabels)
              Positioned(
                left: 10,
                top: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    _MapLegendChip(
                      icon: Icons.storefront_rounded,
                      label: 'Store',
                      color: AppColors.forest,
                    ),
                    SizedBox(width: 6),
                    _MapLegendChip(
                      icon: Icons.home_rounded,
                      label: 'Deliver to',
                      color: AppColors.leaf,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.height,
    required this.radius,
    required this.label,
  });

  final double height;
  final double radius;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.softMintGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.map_rounded,
              color: AppColors.leaf,
              size: 24,
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreMarker extends StatelessWidget {
  const _StoreMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.forest, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330B1F10),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: const Icon(
        Icons.storefront_rounded,
        size: 18,
        color: AppColors.forest,
      ),
    );
  }
}

class _DestinationMarker extends StatelessWidget {
  const _DestinationMarker();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: AppColors.ctaGradient,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40206A2A),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(Icons.home_rounded, size: 17, color: Colors.white),
        ),
        Container(
          width: 3,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.forest,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );
  }
}

class _MapLegendChip extends StatelessWidget {
  const _MapLegendChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0B1F10),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }
}
