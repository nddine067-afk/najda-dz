import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class ClientRequestStatusPage extends StatefulWidget {
  final String requestId;

  const ClientRequestStatusPage({
    super.key,
    required this.requestId,
  });

  @override
  State<ClientRequestStatusPage> createState() => _ClientRequestStatusPageState();
}

class _ClientRequestStatusPageState extends State<ClientRequestStatusPage> {
  final MapController _mapController = MapController();

  static const String _mapTilerKey = 'UbJoSlbVblnENorlRy1z';

  bool _isDone(String currentStatus, String step) {
    const order = [
      'Request Sent',
      'Driver Accepted',
      'On the way',
      'Arrived',
      'In Service',
      'Completed',
    ];

    return order.indexOf(currentStatus) >= order.indexOf(step);
  }

  Color _getStatusColor(String status) {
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
        return Colors.indigo;
      case 'Completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Status'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('requests')
            .doc(widget.requestId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('Request not found'),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'Unknown';

          final double latitude = (data['latitude'] is num)
              ? (data['latitude'] as num).toDouble()
              : 36.75;
          final double longitude = (data['longitude'] is num)
              ? (data['longitude'] as num).toDouble()
              : 3.06;

          final double? driverLat = (data['driverLat'] is num)
              ? (data['driverLat'] as num).toDouble()
              : null;
          final double? driverLng = (data['driverLng'] is num)
              ? (data['driverLng'] as num).toDouble()
              : null;

          final String address = data['address'] ?? 'Unknown location';

          final clientLocation = LatLng(latitude, longitude);
          final driverLocation = (driverLat != null && driverLng != null)
              ? LatLng(driverLat, driverLng)
              : null;

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  children: [
                    // Header
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(gradient: const LinearGradient(
                          colors: [Colors.deepPurple, Colors.purple],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data['fullName'] ?? '',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            data['problem'] ?? '',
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
                              style: TextStyle(
                              color: _getStatusColor(status),
                              fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _topInfoRow(Icons.location_on, address),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Map
                    Container(
                      height: 260,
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
                              initialCenter: driverLocation ?? clientLocation,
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
                                  if (driverLocation != null)
                                    Marker(
                                      point: driverLocation,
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
                                  onTap: () => _centerOnClient(clientLocation),
                                ),
                                const SizedBox(height: 10),
                                _mapCircleButton(
                                  icon: Icons.local_shipping,
                                  onTap: driverLocation == null
                                      ? null
                                      : () => _centerOnDriver(driverLocation),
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

                    // Tracking card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: driverLocation != null
                            ? Colors.blue.withValues(alpha: 0.08)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            driverLocation != null
                                ? Icons.local_shipping
                                : Icons.info_outline,
                            color: driverLocation != null
                                ? Colors.blue
                                : Colors.grey,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              driverLocation != null
                                  ? 'Your driver is being tracked live.'
                                  : 'Waiting for driver location...',
                              style: TextStyle(
                                color: driverLocation != null
                                    ? Colors.blue
                                    : Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      ),

                    const SizedBox(height: 16),
                    // Timeline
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
  Widget _topInfoRow(IconData icon, String text) {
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