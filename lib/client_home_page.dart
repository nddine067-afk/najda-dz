import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'request_assistance_page.dart';
import 'client_request_status_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
class ClientHomePage extends StatelessWidget {
  const ClientHomePage({super.key});

  Future<void> openLatestRequestStatus(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final currentUser = FirebaseAuth.instance.currentUser;

  if (currentUser == null) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Client is not authenticated'),
      ),
    );
    return;
  }

  final query = await FirebaseFirestore.instance
      .collection('requests')
      .where('clientId', isEqualTo: currentUser.uid)
      .orderBy('createdAt', descending: true)
      .limit(1)
      .get();

  if (query.docs.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No request found'),
      ),
    );
    return;
  }

  final latestDoc = query.docs.first;

  navigator.push(
    MaterialPageRoute(
      builder: (_) => ClientRequestStatusPage(
        requestId: latestDoc.id,
      ),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Client Home'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.deepPurple,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Roadside Assistance',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Request help and track your service status easily.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RequestAssistancePage(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(
                  'Request Assistance',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => openLatestRequestStatus(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(
                  'View My Request Status',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}