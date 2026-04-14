import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class DestinationPickerPage extends StatefulWidget {
  const DestinationPickerPage({super.key});

  @override
  State<DestinationPickerPage> createState() => _DestinationPickerPageState();
}

class _DestinationPickerPageState extends State<DestinationPickerPage> {
  static const String _mapTilerKey = 'UbJoSlbVblnENorlRy1z';

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  Timer? _debounce;
  LatLng? _selectedLocation;
  String _selectedAddress = '';
  List<dynamic> _searchResults = <dynamic>[];

  bool _isSearching = false;
  bool _isReverseGeocoding = false;

  Future<void> _searchPlaces(String query) async {
    final trimmed = query.trim();

    if (trimmed.length < 3) {
      if (mounted) {
        setState(() {
          _searchResults = <dynamic>[];
          _isSearching = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isSearching = true;
      });
    }

    try {
      final encodedQuery = Uri.encodeComponent(trimmed);
      final url =
          'https://api.maptiler.com/geocoding/$encodedQuery.json?key=$_mapTilerKey&limit=6';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final features = (data['features'] as List<dynamic>?) ?? <dynamic>[];

        if (mounted) {
          setState(() {
            _searchResults = features;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _searchResults = <dynamic>[];
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _searchResults = <dynamic>[];
        });
      }
    } finally {
      if (mounted) {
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
    if (mounted) {
      setState(() {
        _isReverseGeocoding = true;
      });
    }

    try {
      final url =
          'https://api.maptiler.com/geocoding/${point.longitude},${point.latitude}.json?key=$_mapTilerKey';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final features = (data['features'] as List<dynamic>?) ?? <dynamic>[];

        if (mounted) {
          setState(() {
            _selectedAddress = features.isNotEmpty
                ? (features.first['place_name'] ?? 'Selected destination')
                    .toString()
                : 'Selected destination';
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _selectedAddress = 'Selected destination';
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _selectedAddress = 'Selected destination';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isReverseGeocoding = false;
        });
      }
    }
  }

  void _onMapTap(LatLng point) {
    setState(() {
      _selectedLocation = point;
      _selectedAddress = '';
      _searchResults = <dynamic>[];
      _searchController.clear();
    });

    unawaited(_reverseGeocode(point));
  }

  void _selectSearchResult(dynamic place) {
    final geometry = place['geometry'];
    final coords = geometry?['coordinates'];
    if (coords is! List || coords.length < 2) return;

    final lng = (coords[0] as num).toDouble();
    final lat = (coords[1] as num).toDouble();
    final latLng = LatLng(lat, lng);

    setState(() {
      _selectedLocation = latLng;
      _selectedAddress = (place['place_name'] ?? '').toString();
      _searchResults = <dynamic>[];
      _searchController.clear();
    });

    _mapController.move(latLng, 15);
  }

  void _clearSelection() {
    setState(() {
      _selectedLocation = null;
      _selectedAddress = '';
      _searchResults = <dynamic>[];
      _searchController.clear();
    });
  }

  void _confirmSelection() {
    if (_selectedLocation == null) return;

    Navigator.pop(context, <String, dynamic>{
      'address':
          _selectedAddress.isEmpty ? 'Selected destination' : _selectedAddress,
      'lat': _selectedLocation!.latitude,
      'lng': _selectedLocation!.longitude,
    });
  }

  Widget _buildSearchBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search destination, road, or place...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _searchResults = <dynamic>[];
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
                borderSide: BorderSide(color: Colors.grey.shade200),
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
          if (_isSearching) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              minHeight: 3,
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
          ],
          if (_searchResults.isNotEmpty) ...<Widget>[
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
        boxShadow: <BoxShadow>[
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
          children: <Widget>[
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: const LatLng(36.75, 3.06),
                initialZoom: 6.5,
                onTap: (tapPosition, point) => _onMapTap(point),
              ),
              children: <Widget>[
                TileLayer(
                  urlTemplate:
                      'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$_mapTilerKey',
                ),
                if (_selectedLocation != null)
                  MarkerLayer(
                    markers: <Marker>[
                      Marker(
                        point: _selectedLocation!,
                        width: 70,
                        height: 70,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: <BoxShadow>[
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
                children: <Widget>[
                  _mapActionButton(
                    icon: Icons.center_focus_strong_rounded,
                    onTap: () {
                      if (_selectedLocation != null) {
                        _mapController.move(_selectedLocation!, 15);
                      }
                    },
                  ),
                  if (_selectedLocation != null) ...<Widget>[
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
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  children: <Widget>[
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
                        'Tap on the map to choose the destination',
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
            child: Icon(icon, color: Colors.deepPurple),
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
        children: <Widget>[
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
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.deepPurple.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.place_outlined,
                  color: Colors.deepPurple,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Destination Preview',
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
                    children: <Widget>[
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.1),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Getting destination address...',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        hasSelection
                            ? (_selectedAddress.isEmpty
                                ? 'Selected destination'
                                : _selectedAddress)
                            : 'No destination selected yet',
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
                            : 'Choose by map tap or search',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12.8,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: hasSelection ? _confirmSelection : null,
              icon: const Icon(
                Icons.check_circle_outline_rounded,
                color: Colors.white,
              ),
              label: const Text(
                'Use This Destination',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                disabledBackgroundColor: Colors.grey.shade300,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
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
          'Select Destination',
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
      ),
      body: Column(
        children: <Widget>[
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
