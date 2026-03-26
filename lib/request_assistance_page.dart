import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'client_request_status_page.dart';

class RequestAssistancePage extends StatefulWidget {
  const RequestAssistancePage({super.key});

  @override
  State<RequestAssistancePage> createState() => _RequestAssistancePageState();
}

class _RequestAssistancePageState extends State<RequestAssistancePage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController fullNameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController carTypeController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  String selectedProblem = 'Flat Tire';

  final List<String> problemTypes = [
    'Flat Tire',
    'Battery Problem',
    'Fuel Delivery',
    'Engine Issue',
  ];

  Future<Position> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled');
    }

    permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Location permission denied');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permission permanently denied');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<String> getAddressFromCoordinates(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);

      if (placemarks.isEmpty) {
        return 'Unknown location';
      }

      final place = placemarks.first;

      final locality = (place.locality ?? '').trim();
      final adminArea = (place.administrativeArea ?? '').trim();
      final subLocality = (place.subLocality ?? '').trim();
      final street = (place.street ?? '').trim();

      if (locality.isNotEmpty && adminArea.isNotEmpty) {
        return '$locality, $adminArea';
      }

      if (subLocality.isNotEmpty && locality.isNotEmpty) {
        return '$subLocality, $locality';
      }

      if (street.isNotEmpty && locality.isNotEmpty) {
        return '$street, $locality';
      }

      if (locality.isNotEmpty) {
        return locality;
      }

      if (adminArea.isNotEmpty) {
        return adminArea;
      }

      return 'Unknown location';
    } catch (_) {
      return 'Unknown location';
    }
  }

  Future<void> submitRequest() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final position = await getCurrentLocation();
      final address = await getAddressFromCoordinates(
        position.latitude,
        position.longitude,
      );

      final docRef =
          await FirebaseFirestore.instance.collection('requests').add({
        'userId': 'user1',
        'driverId': null,
        'status': 'Request Sent',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address,
        'createdAt': FieldValue.serverTimestamp(),
        'fullName': fullNameController.text.trim(),
        'phone': phoneController.text.trim(),
        'carType': carTypeController.text.trim(),
        'problem': selectedProblem,
        'description': descriptionController.text.trim(),
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('latest_request_id', docRef.id);

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ClientRequestStatusPage(
            requestId: docRef.id,
          ),
        ),
      );
      } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
        ),
      );
    }
  }

  @override
  void dispose() {
    fullNameController.dispose();
    phoneController.dispose();
    carTypeController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Assistance'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: fullNameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter your name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: carTypeController,
                decoration: const InputDecoration(
                  labelText: 'Car Type',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedProblem,
                items: problemTypes.map((problem) {
                  return DropdownMenuItem<String>(
                    value: problem,
                    child: Text(problem),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    selectedProblem = value!;
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Problem Type',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: submitRequest,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'Send Request',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}