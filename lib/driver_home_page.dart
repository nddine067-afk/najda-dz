import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'service_progress_page.dart';

class DriverHomePage extends StatelessWidget {
  const DriverHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const String currentDriverId = 'driver_1';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Home'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('requests')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final docs = snapshot.data?.docs ?? [];

          return Padding(
            padding: const EdgeInsets.all(16),
            child: docs.isEmpty
                ? const Center(
                    child: Text(
                      'No requests available yet',
                      style: TextStyle(fontSize: 18),
                    ),
                  )
                : Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Available Requests',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Check nearby roadside assistance requests and accept one.',
                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Expanded(
                        child: ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final data =
                                docs[index].data() as Map<String, dynamic>;
                            final docId = docs[index].id;

                            final currentStatus =
                                data['status'] ?? 'Request Sent';
                            final assignedDriverId = data['driverId'];

                            final isTakenByOther =
                                assignedDriverId != null &&
                                assignedDriverId != currentDriverId;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(data['fullName'] ?? 'Unknown Client',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    _row(Icons.build, data['problem'] ?? ''),
                                    _row(
                                      Icons.location_on,
                                      data['address'] ?? 'Unknown location',
                                    ),
                                    _row(Icons.phone, data['phone'] ?? ''),
                                    _row(Icons.directions_car, data['carType'] ?? ''),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Status: $currentStatus',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isTakenByOther
                                              ? Colors.grey
                                              : Colors.deepPurple,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                        onPressed: isTakenByOther
                                            ? null
                                            : () async {
                                                final snap =
                                                    await FirebaseFirestore
                                                        .instance
                                                        .collection('requests')
                                                        .doc(docId)
                                                        .get();

                                                if (!snap.exists) return;

                                                final latestData = snap.data()!;
                                                final latestDriver =
                                                    latestData['driverId'];
                                                final latestStatus =
                                                    latestData['status'];

                                                if (latestDriver != null &&
                                                    latestDriver != currentDriverId) {
                                                  if (!context.mounted) return;

                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    const SnackBar(
                                                      content:
                                                          Text('Already taken'),
                                                    ),
                                                  );
                                                  return;
                                                }

                                                if (latestStatus ==
                                                        'Request Sent' &&
                                                    latestDriver == null) {await FirebaseFirestore
                                                      .instance
                                                      .collection('requests')
                                                      .doc(docId)
                                                      .update({
                                                    'status': 'Driver Accepted',
                                                    'driverId': currentDriverId,
                                                  });
                                                }

                                                if (!context.mounted) return;

                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        ServiceProgressPage(
                                                      requestId: docId,
                                                    ),
                                                  ),
                                                );
                                              },
                                        child: Text(
                                          isTakenByOther
                                              ? 'Taken'
                                              : currentStatus == 'Request Sent'
                                                  ? 'Accept Request'
                                                  : 'Continue Service',
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _row(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}