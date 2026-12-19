import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../services/location_service.dart';
import '../services/route_service.dart';
import '../theme/app_colors.dart';
import '../widgets/gradient_app_bar.dart';
import '../widgets/gradient_button.dart';

/// Map pin picker. The route/distance is calculated only after the customer
/// confirms the pin, so a network failure cannot silently change the fee.
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({
    super.key,
    this.initialPoint,
    this.routeService,
    this.locationService,
  });

  final LatLng? initialPoint;
  final RouteService? routeService;
  final LocationService? locationService;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const LatLng _storePoint = LatLng(
    AppConfig.storeLat,
    AppConfig.storeLng,
  );
  // Keep searches at most one per second to respect Nominatim's public usage
  // policy; ORS requests tolerate the same debounce.
  static const Duration _searchDebounceDelay = Duration(seconds: 1);

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  late LatLng _selected;
  bool _resolving = false;
  bool _locating = false;
  bool _searching = false;
  bool _locationSettings = false;
  String? _error;
  String? _searchMessage;
  List<PlaceSuggestion> _suggestions = const <PlaceSuggestion>[];
  Timer? _searchDebounce;
  int _searchRequest = 0;

  RouteService get _routes =>
      widget.routeService ?? context.read<RouteService>();

  LocationService get _locations =>
      widget.locationService ?? context.read<LocationService>();

  @override
  void initState() {
    super.initState();
    _selected = widget.initialPoint ?? _storePoint;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _movePin(LatLng point, {double zoom = 16}) {
    setState(() {
      _selected = point;
      _error = null;
      _locationSettings = false;
    });
    _mapController.move(point, zoom);
  }

  /// Calculates road distance and address for the selected pin, then returns it.
  Future<void> _confirm() async {
    if (_resolving || _locating) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _resolving = true;
      _error = null;
      _locationSettings = false;
    });
    try {
      final location = await _routes.resolveDestination(_selected);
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

  /// Centers the pin on the device's GPS position and clears old search results.
  Future<void> _useCurrentLocation() async {
    if (_locating || _resolving) {
      return;
    }
    FocusScope.of(context).unfocus();
    _searchDebounce?.cancel();
    _searchRequest++;
    setState(() {
      _locating = true;
      _error = null;
      _locationSettings = false;
      _suggestions = const <PlaceSuggestion>[];
      _searchMessage = null;
    });
    try {
      final point = await _locations.getCurrentLocation();
      if (!mounted) {
        return;
      }
      _movePin(point);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Moved to your current location.')),
      );
    } on LocationFailure catch (failure) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = failure.message;
        _locationSettings = failure.canOpenSettings;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Could not get your current location. Please retry.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _locating = false;
        });
      }
    }
  }

  Future<void> _openLocationSettings() async {
    setState(() {
      _locationSettings = false;
    });
    await _locations.openAppSettings();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    // Invalidate any in-flight request immediately so late results can never
    // overwrite the current input state.
    _searchRequest++;
    final query = value.trim();
    setState(() {
      _searching = false;
      _suggestions = const <PlaceSuggestion>[];
      _searchMessage = null;
    });
    if (query.length < 3) {
      return;
    }
    _searchDebounce = Timer(_searchDebounceDelay, () => _searchPlaces(query));
  }

  void _submitSearch(String value) {
    _searchDebounce?.cancel();
    _searchRequest++;
    final query = value.trim();
    if (query.length < 3) {
      setState(() {
        _searching = false;
        _suggestions = const <PlaceSuggestion>[];
        _searchMessage = 'Type at least 3 characters to search.';
      });
      return;
    }
    _searchPlaces(query);
  }

  Future<void> _searchPlaces(String query) async {
    final request = ++_searchRequest;
    setState(() {
      _searching = true;
      _searchMessage = null;
      _suggestions = const <PlaceSuggestion>[];
    });
    try {
      final results = await _routes.searchPlaces(query);
      if (!mounted || request != _searchRequest) {
        return;
      }
      setState(() {
        _searching = false;
        _suggestions = results;
        _searchMessage = results.isEmpty
            ? 'No places found for "$query". Try a landmark or area.'
            : null;
      });
    } on RouteFailure catch (failure) {
      if (!mounted || request != _searchRequest) {
        return;
      }
      setState(() {
        _searching = false;
        _searchMessage = failure.message;
      });
    } catch (_) {
      if (!mounted || request != _searchRequest) {
        return;
      }
      setState(() {
        _searching = false;
        _searchMessage = 'Could not search places. Please retry.';
      });
    }
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchRequest++;
    _searchController.clear();
    setState(() {
      _searching = false;
      _suggestions = const <PlaceSuggestion>[];
      _searchMessage = null;
    });
  }

  void _selectSuggestion(PlaceSuggestion place) {
    _searchDebounce?.cancel();
    _searchRequest++;
    _searchController.text = place.label;
    _searchController.selection = TextSelection.collapsed(
      offset: place.label.length,
    );
    _searchDebounce?.cancel();
    _searchFocusNode.unfocus();
    setState(() {
      _searching = false;
      _suggestions = const <PlaceSuggestion>[];
      _searchMessage = null;
    });
    _movePin(place.point);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const GradientAppBar(title: 'Choose delivery location'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selected,
                      initialZoom: 14,
                      onTap: (_, point) {
                        _searchFocusNode.unfocus();
                        setState(() {
                          _suggestions = const <PlaceSuggestion>[];
                          _searchMessage = null;
                        });
                        _movePin(point);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.onlinegrocerystore',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _storePoint,
                            width: 42,
                            height: 42,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.forest,
                                  width: 2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33206A2A),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.storefront_rounded,
                                size: 20,
                                color: AppColors.forest,
                              ),
                            ),
                          ),
                          Marker(
                            point: _selected,
                            width: 52,
                            height: 52,
                            child: Container(
                              alignment: Alignment.center,
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  gradient: AppColors.ctaGradient,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x40206A2A),
                                      blurRadius: 10,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.home_rounded,
                                  size: 20,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      ExpandableAttributionLayer(
                        expandedBuilder: (context) =>
                            const Text('© OpenStreetMap contributors'),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchBox(),
                        const SizedBox(height: 8),
                        if (_suggestions.isNotEmpty)
                          _buildSuggestions()
                        else if (_searchMessage != null)
                          _buildSearchMessage()
                        else
                          _buildInstruction(textTheme),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x1A0B1F10),
                    blurRadius: 22,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            gradient: AppColors.headerGradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on_outlined,
                            size: 19,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Delivery pin',
                                style: textTheme.titleMedium?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_selected.latitude.toStringAsFixed(5)}, '
                                '${_selected.longitude.toStringAsFixed(5)}',
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _error!,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                            if (_locationSettings)
                              TextButton(
                                onPressed: _openLocationSettings,
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Open app settings'),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const ValueKey('map-current-location'),
                      onPressed: _locating || _resolving
                          ? null
                          : _useCurrentLocation,
                      icon: _locating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 18),
                      label: Text(
                        _locating
                            ? 'Finding your current location...'
                            : 'Use my current location',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.forest,
                        side: const BorderSide(color: AppColors.borderStrong),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GradientButton(
                      label: _resolving
                          ? 'Calculating road distance...'
                          : 'Use this location',
                      icon: Icons.route_outlined,
                      isLoading: _resolving,
                      onPressed: _resolving || _locating ? null : _confirm,
                    ),
                    if (_error != null && !_locationSettings)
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

  Widget _buildSearchBox() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0B1F10),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 6),
          const Icon(Icons.search_rounded, size: 21, color: AppColors.forest),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              key: const ValueKey('map-place-search'),
              controller: _searchController,
              focusNode: _searchFocusNode,
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: _submitSearch,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppColors.charcoal,
              ),
              decoration: InputDecoration(
                hintText: 'Search area, street, landmark',
                hintStyle: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textHint,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (_searching)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_searchController.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              onPressed: _clearSearch,
              icon: const Icon(
                Icons.close_rounded,
                size: 19,
                color: AppColors.textSecondary,
              ),
            )
          else
            const SizedBox(width: 6),
        ],
      ),
    );
  }

  Widget _buildInstruction(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B1F10),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.touch_app_outlined,
              size: 15,
              color: AppColors.forest,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Tap the map, search above, or use your current location.',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchMessage() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140B1F10),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _searchMessage!,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.charcoal,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 240),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0B1F10),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _suggestions.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: AppColors.border),
        itemBuilder: (context, index) {
          final place = _suggestions[index];
          return ListTile(
            dense: true,
            leading: const Icon(
              Icons.location_on_outlined,
              size: 19,
              color: AppColors.forest,
            ),
            title: Text(
              place.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.charcoal,
              ),
            ),
            onTap: () => _selectSuggestion(place),
          );
        },
      ),
    );
  }
}
