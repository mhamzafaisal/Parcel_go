import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/themed_tile_layer.dart';
import '../../../data/models/place_result.dart';
import '../../../data/services/geocoding_service.dart';
import '../../../data/services/location_service.dart';
import '../../profile/address_providers.dart';

class PickerArgs {
  final String title;
  final PlaceResult? initial;
  const PickerArgs({required this.title, this.initial});
}

class LocationPickerScreen extends ConsumerStatefulWidget {
  final PickerArgs args;
  const LocationPickerScreen({super.key, required this.args});

  @override
  ConsumerState<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  static const _defaultCenter = LatLng(31.4504, 73.1350);

  final _map = MapController();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  bool _mapReady = false;
  bool _pendingMove = false;
  double _pendingZoom = 17;
  late LatLng _center;
  String? _address;
  bool _resolving = false;
  int _requestId = 0;
  Timer? _debounce;

  List<SearchHit> _hits = [];
  int? _selectedHit;
  bool _searching = false;
  String? _searchMessage;

  @override
  void initState() {
    super.initState();
    final initial = widget.args.initial;
    _center = initial?.latLng ?? _defaultCenter;
    _address = initial?.address;
    if (initial == null) _useMyLocation(silent: true);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _useMyLocation({bool silent = false}) async {
    try {
      final pos = await LocationService.getCurrentPosition();
      if (!mounted) return;
      _goTo(LatLng(pos.latitude, pos.longitude));
    } on LocationException catch (e) {
      if (!silent && mounted) _snack(e.message);
    } catch (_) {
      if (!silent && mounted) _snack('Could not get your location.');
    }
  }

  void _goTo(LatLng point, {String? address, double zoom = 17}) {
    _debounce?.cancel();
    _requestId++;
    setState(() {
      _center = point;
      _address = address;
      _resolving = false;
    });
    if (_mapReady) {
      _map.move(point, zoom);
    } else {
      _pendingMove = true;
      _pendingZoom = zoom;
    }
    if (address == null) _resolve(point);
  }

  void _scheduleResolve() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      _resolve(_center);
    });
    if (!_resolving) setState(() => _resolving = true);
  }

  Future<void> _resolve(LatLng point) async {
    final id = ++_requestId;
    if (mounted) setState(() => _resolving = true);
    String? result;
    try {
      result = await ref.read(geocodingServiceProvider).reverse(point);
    } catch (_) {
      result = null;
    }
    if (!mounted || id != _requestId) return;
    setState(() {
      _address =
          result ??
          'Pinned location (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})';
      _resolving = false;
    });
  }

  /// Address likh kar Enter: map khud sab se achhe match par chala jata hai
  Future<void> _search() async {
    final q = _searchController.text.trim();
    _searchFocus.unfocus();
    if (q.length < 3) {
      setState(() {
        _hits = [];
        _selectedHit = null;
        _searchMessage = 'Type at least 3 letters';
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchMessage = null;
    });
    try {
      final result = await ref
          .read(geocodingServiceProvider)
          .searchSmart(q, near: _center);
      if (!mounted) return;
      if (result.hits.isEmpty) {
        setState(() {
          _hits = [];
          _selectedHit = null;
          _searchMessage =
              'No places found. Try the area name or a nearby landmark.';
        });
      } else {
        final best = result.hits.first;
        setState(() {
          _hits = result.hits;
          _selectedHit = 0;
          _searchMessage = result.approximate
              ? 'Exact address not found. Showing the closest area.'
              : null;
        });
        _goTo(best.place.latLng, address: best.place.address, zoom: best.zoom);
      }
    } on GeocodingException catch (e) {
      if (!mounted) return;
      setState(() {
        _hits = [];
        _selectedHit = null;
        _searchMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hits = [];
        _selectedHit = null;
        _searchMessage = 'Search failed. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _selectHit(int i) {
    final hit = _hits[i];
    setState(() => _selectedHit = i);
    _goTo(hit.place.latLng, address: hit.place.address, zoom: hit.zoom);
  }

  void _hideHits() {
    setState(() {
      _hits = [];
      _selectedHit = null;
      _searchMessage = null;
    });
  }

  void _confirm() {
    final address = _address;
    if (address == null || _resolving) {
      _snack('Please wait, finding the address...');
      return;
    }
    context.pop(
      PlaceResult(
        address: address,
        latitude: _center.latitude,
        longitude: _center.longitude,
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final addressText = _resolving
        ? 'Finding address...'
        : (_address ?? 'Move the map to choose a place');
    final saved = ref.watch(savedAddressesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(widget.args.title)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 16,
              onMapReady: () {
                _mapReady = true;
                if (_pendingMove) {
                  _pendingMove = false;
                  _map.move(_center, _pendingZoom);
                }
              },
              onPositionChanged: (camera, hasGesture) {
                _center = camera.center;
                if (hasGesture) {
                  _scheduleResolve();
                  // Map hilao to purane natayej ki list chhup jaye
                  if (_hits.isNotEmpty) {
                    setState(() {
                      _hits = [];
                      _selectedHit = null;
                    });
                  }
                }
              },
            ),
            children: [
              ThemedTileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.hamza.parcelgo.parcel_go',
              ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('\u00a9 OpenStreetMap contributors'),
                ],
              ),
            ],
          ),

          // Beech wala pin (nok bilkul center par)
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 44),
                child: Icon(
                  Icons.location_on,
                  size: 44,
                  color: AppColors.green,
                ),
              ),
            ),
          ),

          // Search
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    autofocus: widget.args.initial == null,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      hintText: 'Type an address and press Enter',
                      prefixIcon: Icon(Icons.search, color: context.muted),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              ),
                            )
                          : IconButton(
                              tooltip: 'Search',
                              onPressed: _search,
                              icon: const Icon(
                                Icons.arrow_forward,
                                color: AppColors.green,
                              ),
                            ),
                    ),
                  ),
                ),
                if (saved.isNotEmpty &&
                    _hits.isEmpty &&
                    _searchMessage == null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: saved.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final a = saved[i];
                        return ActionChip(
                          backgroundColor: context.surface,
                          avatar: const Icon(
                            Icons.bookmark_outline,
                            size: 18,
                            color: AppColors.green,
                          ),
                          label: Text(a.label),
                          onPressed: () =>
                              _goTo(a.place.latLng, address: a.place.address),
                        );
                      },
                    ),
                  ),
                ],
                if (_searchMessage != null) ...[
                  const SizedBox(height: 8),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: context.muted),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_searchMessage!)),
                      ],
                    ),
                  ),
                ],
                if (_hits.length > 1) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 240),
                    decoration: BoxDecoration(
                      color: context.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: context.isDark
                          ? Border.all(color: context.line)
                          : null,
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.shadow,
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Other matches. Tap one if the first is wrong.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Hide',
                                  onPressed: _hideHits,
                                  icon: Icon(Icons.close, color: context.muted),
                                ),
                              ],
                            ),
                          ),
                          Flexible(
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              itemCount: _hits.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: context.line),
                              itemBuilder: (context, i) {
                                final p = _hits[i].place;
                                final selected = _selectedHit == i;
                                return ListTile(
                                  dense: true,
                                  leading: Icon(
                                    selected
                                        ? Icons.check_circle
                                        : Icons.place_outlined,
                                    color: AppColors.green,
                                  ),
                                  title: Text(
                                    p.address,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () => _selectHit(i),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Neeche: my-location button aur address card
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FloatingActionButton.small(
                      heroTag: 'picker_my_location',
                      backgroundColor: context.surface,
                      foregroundColor: AppColors.green,
                      onPressed: () => _useMyLocation(),
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: AppColors.green,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                addressText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        PrimaryButton(
                          label: 'Confirm location',
                          onPressed: _confirm,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
