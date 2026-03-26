import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'service_completed_page.dart';

class ServiceProgressPage extends StatefulWidget {
  final String requestId;

  const ServiceProgressPage({
    super.key,
    required this.requestId,
  });

  @override
  State<ServiceProgressPage> createState() => _ServiceProgressPageState();
}

class _ServiceProgressPageState extends State<ServiceProgressPage> {
  final MapController _mapController = MapController();

  Timer? _locationTimer;

  List<LatLng> _routePoints = [];
  LatLng? _lastSentDriverLocation;
  LatLng? _lastRouteStart;
  LatLng? _lastRouteEnd;

  double? _routeDistanceKm;
  double? _routeDurationMin;

  bool _isFetchingRoute = false;

  static const String _mapTilerKey = 'UbJoSlbVblnENorlRy1z';

  @override
  void initState() {
    super.initState();
    _refreshDriverLocation();

    _locationTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _refreshDriverLocation(),
    );
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  bool _isLocationClose(LatLng a, LatLng b, {double threshold = 0.00005}) {
    final latDiff = (a.latitude - b.latitude).abs();
    final lngDiff = (a.longitude - b.longitude).abs();
    return latDiff < threshold && lngDiff < threshold;
  }

  Future<void> _refreshDriverLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final newLocation = LatLng(position.latitude, position.longitude);

      if (_lastSentDriverLocation != null &&
          _isLocationClose(_lastSentDriverLocation!, newLocation)) {
        return;
      }

      _lastSentDriverLocation = newLocation;

      await FirebaseFirestore.instance
          .collection('requests')
          .doc(widget.requestId)
          .update({
        'driverLat': position.latitude,
        'driverLng': position.longitude,
      });
    } catch (e) {
      debugPrint('Driver location update error: $e');
    }
  }

  Future<void> _loadRoute(LatLng start, LatLng end) async {
    if (_isFetchingRoute) return;

    _isFetchingRoute = true;

    final url =
        'https://router.project-osrm.org/route/v1/driving/'
        '${start.longitude},${start.latitude};'
        '${end.longitude},${end.latitude}'
        '?overview=full&geometries=geojson';

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode != 200) {
        return;
      }

      final data = json.decode(response.body) as Map<String, dynamic>;
      final routes = data['routes'] as List<dynamic>?;

      if (routes == null || routes.isEmpty) {
        return;
      }

      final firstRoute = routes.first as Map<String, dynamic>;
      final geometry = firstRoute['geometry'] as Map<String, dynamic>?;
      final coordinates = geometry?['coordinates'] as List<dynamic>?;

      if (coordinates == null || coordinates.isEmpty) {
        return;
      }

      final distanceMeters = (firstRoute['distance'] as num?)?.toDouble();
      final durationSeconds = (firstRoute['duration'] as num?)?.toDouble();

      final points = coordinates.map<LatLng>((dynamic coord) {
        final pair = coord as List<dynamic>;
        return LatLng(
          (pair[1] as num).toDouble(),
          (pair[0] as num).toDouble(),
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        _routePoints = points;
        _lastRouteStart = start;
        _lastRouteEnd = end;
        _routeDistanceKm =
            distanceMeters != null ? distanceMeters / 1000 : null;
        _routeDurationMin =
            durationSeconds != null ? durationSeconds / 60 : null;
      });
    } catch (e) {
      debugPrint('Route error: $e');
    } finally {
      _isFetchingRoute = false;
    }
  }

  void _maybeLoadRoute(LatLng? start, LatLng end) {
    if (start == null) return;

    if (_lastRouteStart != null &&
        _lastRouteEnd != null &&
        _isLocationClose(_lastRouteStart!, start) &&
        _isLocationClose(_lastRouteEnd!, end)) {
      return;
    }

    unawaited(_loadRoute(start, end));
  }

  Future<void> _updateStatus(String status) async {
    await FirebaseFirestore.instance
        .collection('requests')
        .doc(widget.requestId)
        .update({'status': status});
  }

  String _getActionText(String status) {
    switch (status) {
      case 'Request Sent':
        return 'Accept Request';
      case 'Driver Accepted':
        return 'Start Driving';
      case 'On the way':
        return 'Mark as Arrived';
      case 'Arrived':
        return 'Start Service';
      case 'In Service':
        return 'Complete Service';
      case 'Completed':
        return 'Finish';
      default:
        return 'Update';
    }
  }

  Color _getActionColor(String status) {
    switch (status) {
      case 'Request Sent':
        return Colors.deepPurple;
      case 'Driver Accepted':
        return Colors.orange;
      case 'On the way':
        return Colors.blue;
      case 'Arrived':
        return Colors.teal;
      case 'In Service':
        return Colors.green;
      case 'Completed':
        return Colors.deepPurple;
      default:
        return Colors.grey;
    }
  }

  Future<void> _handleAction(String status) async {
    if (status == 'Request Sent') {
      await _updateStatus('Driver Accepted');
      return;
    }

    if (status == 'Driver Accepted') {
      await _updateStatus('On the way');
      return;
    }

    if (status == 'On the way') {
      await _updateStatus('Arrived');
      return;
    }

    if (status == 'Arrived') {
      await _updateStatus('In Service');
      return;
    }

    if (status == 'In Service') {
      await _updateStatus('Completed');

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ServiceCompletedPage(),
        ),
      );
      return;
    }

    if (status == 'Completed') {
      if (!mounted) return;
      Navigator.of(context).pop();
    }
  }

  bool _isDone(String currentStatus, String step) {
    const order = <String>[
      'Request Sent',
      'Driver Accepted',
      'On the way',
      'Arrived',
      'In Service',
      'Completed',
    ];

    return order.indexOf(currentStatus) >= order.indexOf(step);
  }

  void _centerOnClient(LatLng clientLocation) {
    _mapController.move(clientLocation, 15);
  }

  void _centerOnDriver(LatLng? driverLocation) {
    if (driverLocation != null) {
      _mapController.move(driverLocation, 15);
    }
  }

  void _zoomIn() {
    _mapController.move(
      _mapController.camera.center,
      _mapController.camera.zoom + 1,
    );
  }

  void _zoomOut() {
    _mapController.move(
      _mapController.camera.center,
      _mapController.camera.zoom - 1,
    );
  }

  Widget _routeInfoCard() {
    if (_routeDistanceKm == null && _routeDurationMin == null) {
      return const SizedBox.shrink();
    }

    final distanceText = _routeDistanceKm != null
        ? '${_routeDistanceKm!.toStringAsFixed(1)} km'
        : '--';

    final etaText = _routeDurationMin != null
        ? '${_routeDurationMin!.round()} min'
        : '--';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.route, color: Colors.deepPurple),
                const SizedBox(width: 8),
                Text(
                  distanceText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.access_time, color: Colors.orange),
                const SizedBox(width: 8),
                Text(
                  etaText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service Progress'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('requests')
            .doc(widget.requestId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('Request not found'),
            );
          }

          final data = snapshot.data!.data()!;
          final status = (data['status'] as String?) ?? 'Unknown';
          final address = (data['address'] as String?) ?? 'Unknown location';

          final latitude = (data['latitude'] is num)
              ? (data['latitude'] as num).toDouble()
              : 36.75;

          final longitude = (data['longitude'] is num)
              ? (data['longitude'] as num).toDouble()
              : 3.06;

          final driverLat = (data['driverLat'] is num)
              ? (data['driverLat'] as num).toDouble()
              : null;

          final driverLng = (data['driverLng'] is num)
              ? (data['driverLng'] as num).toDouble()
              : null;

          final clientLocation = LatLng(latitude, longitude);

          final liveDriverLocation = (driverLat != null && driverLng != null)
              ? LatLng(driverLat, driverLng)
              : _lastSentDriverLocation;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            _maybeLoadRoute(liveDriverLocation, clientLocation);
          });

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Colors.deepPurple, Colors.purple],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (data['fullName'] as String?) ?? '',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (data['problem'] as String?) ?? '',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _topMiniInfo(
                                  Icons.phone,
                                  (data['phone'] as String?) ?? 'No phone',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _topMiniInfo(
                                  Icons.directions_car,
                                  (data['carType'] as String?) ?? 'No car type',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _topWideInfo(
                            Icons.description,
                            (data['description'] as String?) ??
                                'No description',
                          ),
                          const SizedBox(height: 10),
                          _topWideInfo(
                            Icons.location_on,
                            address,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 250,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: clientLocation,
                              initialZoom: 15,
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.all,
                              ),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$_mapTilerKey',
                                userAgentPackageName: 'com.example.app',
                              ),
                              if (_routePoints.isNotEmpty)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: _routePoints,
                                      strokeWidth: 4,
                                      color: Colors.deepPurple,
                                    ),
                                  ],
                                ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: clientLocation,
                                    width: 60,
                                    height: 60,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: Colors.red,
                                      size: 42,
                                    ),
                                  ),
                                  if (liveDriverLocation != null)
                                    Marker(
                                      point: liveDriverLocation,
                                      width: 55,
                                      height: 55,
                                      child: const Icon(
                                        Icons.local_shipping,
                                        color: Colors.blue,
                                        size: 34,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: Column(
                              children: [
                                _mapCircleButton(
                                  icon: Icons.my_location,
                                  onTap: liveDriverLocation == null
                                      ? null
                                      : () => _centerOnDriver(
                                            liveDriverLocation,
                                          ),
                                ),
                                const SizedBox(height: 10),
                                _mapCircleButton(
                                  icon: Icons.person_pin_circle,
                                  onTap: () => _centerOnClient(clientLocation),
                                ),
                                const SizedBox(height: 10),
                                _mapCircleButton(
                                  icon: Icons.add,
                                  onTap: _zoomIn,
                                ),
                                const SizedBox(height: 10),
                                _mapCircleButton(
                                  icon: Icons.remove,
                                  onTap: _zoomOut,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _routeInfoCard(),
                    const SizedBox(height: 16),
                    Theme(
                      data: Theme.of(context).copyWith(
                        dividerColor: Colors.transparent,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: ExpansionTile(
                          title: const Text(
                            'Service Timeline',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Tap to view progress steps'),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          children: [
                            _buildStep(
                              'Request Sent',
                              _isDone(status, 'Request Sent'),
                            ),
                            _buildStep(
                              'Driver Accepted',
                              _isDone(status, 'Driver Accepted'),
                            ),
                            _buildStep(
                              'On the way',
                              _isDone(status, 'On the way'),
                            ),
                            _buildStep(
                              'Arrived',
                              _isDone(status, 'Arrived'),
                            ),
                            _buildStep(
                              'In Service',
                              _isDone(status, 'In Service'),
                            ),
                            _buildStep(
                              'Completed',
                              _isDone(status, 'Completed'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 16,
                bottom: 20,
                child: SizedBox(
                  width: 180,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _getActionColor(status),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      elevation: 8,
                    ),
                    onPressed: () => _handleAction(status),
                    child: Text(
                      _getActionText(status),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStep(String text, bool active) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(
            active ? Icons.check_circle : Icons.radio_button_unchecked,
            color: active ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topMiniInfo(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topWideInfo(IconData icon, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapCircleButton({
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            icon,
            color: onTap == null ? Colors.grey : Colors.deepPurple,
            size: 22,
          ),
        ),
      ),
    );
  }
}