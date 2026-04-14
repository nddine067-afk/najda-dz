import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class DriverServiceAreaPickerPage extends StatefulWidget {
  const DriverServiceAreaPickerPage({super.key});

  @override
  State<DriverServiceAreaPickerPage> createState() =>
      _DriverServiceAreaPickerPageState();
}

class _DriverServiceAreaPickerPageState
    extends State<DriverServiceAreaPickerPage> {
  final MapController _mapController = MapController();

  static const String _mapTilerKey = 'UbJoSlbVblnENorlRy1z';

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  LatLng? _selectedLocation;
  String _selectedAddress = '';
  List<dynamic> _searchResults = [];

  bool _isSearching = false;
  bool _isReverseGeocoding = false;
  bool _isUsingCurrentLocation = false;

  Future<void> _searchPlaces(String query) async {
    final trimmed = query.trim();

    if (trimmed.length < 3) {
      if (!mounted) return;
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _isSearching = true;
    });

    try {
      final encodedQuery = Uri.encodeComponent(trimmed);
      final url =
          'https://api.maptiler.com/geocoding/$encodedQuery.json?key=$_mapTilerKey&limit=6';

      final res = await http.get(Uri.parse(url));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (!mounted) return;
        setState(() {
          _searchResults = data['features'] ?? [];
        });
      } else {
        if (!mounted) return;
        setState(() {
          _searchResults = [];
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchResults = [];
      });
    } finally {
      if (!mounted) {
      setState(() {
        _isSearching = false;
      });
    }
   }
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) {
      _debounce!.cancel();
    }

    _debounce = Timer(const Duration(milliseconds: 450), () {
      _searchPlaces(value);
    });
  }

  Future<void> _reverseGeocode(LatLng point) async {
    if (!mounted) return;
    setState(() {
      _isReverseGeocoding = true;
    });

    try {
      final url =
          'https://api.maptiler.com/geocoding/${point.longitude},${point.latitude}.json?key=$_mapTilerKey';

      final res = await http.get(Uri.parse(url));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        final features = data['features'] as List<dynamic>? ?? [];

        if (!mounted) return;
        setState(() {
          _selectedAddress = features.isNotEmpty
              ? (features.first['place_name'] ?? 'Selected area').toString()
              : 'Selected area';
        });
      } else {
        if (!mounted) return;
        setState(() {
          _selectedAddress = 'Selected area';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _selectedAddress = 'Selected area';
      });
    } finally {
      if (!mounted) {
      setState(() {
        _isReverseGeocoding = false;
      });
    }
    }
  }

  void _onMapTap(LatLng point) {
    setState(() {
      _selectedLocation = point;
      _searchResults.clear();
      _searchController.clear();
      _selectedAddress = '';
    });

    _reverseGeocode(point);
  }

  Future<void> _useMyCurrentLocation() async {
    if (!mounted) return;
    setState(() {
      _isUsingCurrentLocation = true;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar('Location services are disabled');
        return;
      }

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnackBar('Location permission is required');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final point = LatLng(position.latitude, position.longitude);

      if (!mounted) return;
      setState(() {
        _selectedLocation = point;
        _searchResults.clear();
        _searchController.clear();
        _selectedAddress = '';
      });

      _mapController.move(point, 15);
      await _reverseGeocode(point);
    } catch (_) {
      _showSnackBar('Failed to get current location');
    } finally {
      if (!mounted) {
      setState(() {
        _isUsingCurrentLocation = false;
      });
    }
    }
  }

  void _clearSelection() {
    setState(() {
      _selectedLocation = null;
      _selectedAddress = '';
      _searchResults.clear();
      _searchController.clear();
    });
  }

  void _selectSearchResult(dynamic place) {
    final coords = place['geometry']?['coordinates'];
    if (coords == null || coords is! List || coords.length < 2) return;

    final latLng = LatLng(coords[1], coords[0]);

    setState(() {
      _selectedLocation = latLng;
      _selectedAddress = (place['place_name'] ?? '').toString();
      _searchResults.clear();
      _searchController.clear();
    });

    _mapController.move(latLng, 15);
  }

  void _confirmSelection() {
    if (_selectedLocation == null) return;

    Navigator.pop(context, {
      'address': _selectedAddress.isEmpty ? 'Selected area' : _selectedAddress,
      'lat': _selectedLocation!.latitude,
      'lng': _selectedLocation!.longitude,
    });
  }

  void _showSnackBar(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildSearchBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search city, road, or area...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _searchResults.clear();
                        });
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFFF7F6FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: Colors.grey.shade200,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(
                  color: Colors.deepPurple,
                  width: 1.4,
                ),
              ),
            ),
          ),
          if (_isSearching) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              minHeight: 3,
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
          ],
          if (_searchResults.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: const Color(0xFFF9F8FD),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _searchResults.length,
               separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: Colors.grey.shade200,
                ),
                itemBuilder: (context, index) {
                  final place = _searchResults[index];
                  final title = (place['place_name'] ?? '').toString();

                  return ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.place_outlined,
                        color: Colors.deepPurple,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    onTap: () => _selectSearchResult(place),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMapCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: const LatLng(36.75, 3.06),
                initialZoom: 6.5,
                onTap: (tapPosition, point) => _onMapTap(point),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$_mapTilerKey',
                ),
                if (_selectedLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _selectedLocation!,
                        width: 70,
                        height: 70,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.14),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.location_pin,
                                color: Colors.red,
                                size: 34,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            Positioned(
              top: 14,
              right: 14,
              child: Column(
                children: [
                  _mapActionButton(
                    icon: Icons.my_location_rounded,
                    onTap: _isUsingCurrentLocation ? null : _useMyCurrentLocation,
                    isLoading: _isUsingCurrentLocation,
                  ),
                  const SizedBox(height: 10),
                  _mapActionButton(
                    icon: Icons.layers_outlined,
                    onTap: () {
                      _showSnackBar('Map layer is currently fixed to Streets');
                    },
                  ),
                  if (_selectedLocation != null) ...[
                    const SizedBox(height: 10),
                    _mapActionButton(
                      icon: Icons.delete_outline_rounded,
                      onTap: _clearSelection,
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.touch_app_rounded,
                        color: Colors.deepPurple,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Tap on the map to choose your coverage center',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.2,
                        ),
                      ),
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

  Widget _mapActionButton({
    required IconData icon,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 50,
          height: 50,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : Icon(icon, color: Colors.deepPurple),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    final hasSelection = _selectedLocation != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4.5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(30),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.deepPurple.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.radar_outlined,
                  color: Colors.deepPurple,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Coverage Center Preview',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                  ),
                ),
              ),
              if (hasSelection)
                TextButton(
                  onPressed: _clearSelection,
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F7FC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: _isReverseGeocoding
                ? const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.1),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Getting selected address...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasSelection
                            ? (_selectedAddress.isEmpty
                                ? 'Selected area'
                                : _selectedAddress)
                            : 'No location selected yet',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.2,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasSelection
                            ? '${_selectedLocation!.latitude.toStringAsFixed(5)}, ${_selectedLocation!.longitude.toStringAsFixed(5)}'
                            : 'Choose by map tap, search, or current location',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12.8,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUsingCurrentLocation ? null : _useMyCurrentLocation,
                  icon: const Icon(Icons.my_location_rounded),
                  label: const Text('My Location'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: hasSelection ? _confirmSelection : null,
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Use This Point',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    disabledBackgroundColor: Colors.grey.shade300,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F4FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Pick Coverage Center',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              tooltip: 'Use my location',
              onPressed: _isUsingCurrentLocation ? null : _useMyCurrentLocation,
              icon: _isUsingCurrentLocation
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.1),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: _buildSearchBox(),
          ),
          Expanded(
            child: _buildMapCard(),
          ),
          _buildBottomPanel(),
        ],
      ),
    );
  }
}