import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'client_request_status_page.dart';
import 'destination_picker_page.dart';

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
  final TextEditingController customProblemController = TextEditingController();

  bool _isSubmitting = false;
  String selectedProblem = 'Flat Tire';
  static const String customProblemValue = 'Other';

  String? destinationAddress;
  double? destinationLat;
  double? destinationLng;

  final List<String> problemTypes = const [
    'Flat Tire',
    'Battery Problem',
    'Fuel Delivery',
    'Engine Issue',
    customProblemValue,
  ];

  Future<Position> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled');
    }

    var permission = await Geolocator.checkPermission();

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

  Future<void> _pickDestination() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => const DestinationPickerPage(),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      destinationAddress = result['address'] as String?;
      destinationLat = (result['lat'] as num?)?.toDouble();
      destinationLng = (result['lng'] as num?)?.toDouble();
    });
  }

  Future<void> submitRequest() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    final finalProblem = selectedProblem == customProblemValue
        ? customProblemController.text.trim()
        : selectedProblem;

    if (finalProblem.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the problem type'),
        ),
      );
      return;
    }

    if (destinationLat == null ||
        destinationLng == null ||
        destinationAddress == null ||
        destinationAddress!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select destination first'),
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final position = await getCurrentLocation();
      final address = await getAddressFromCoordinates(position.latitude,
        position.longitude,
      );

      final currentUser = FirebaseAuth.instance.currentUser;

if (currentUser == null) {
  throw Exception('Client is not authenticated');
}

final docRef =
    await FirebaseFirestore.instance.collection('requests').add({
  'clientId': currentUser.uid,
  'driverId': null,
  'status': 'Request Sent',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address,
        'destinationAddress': destinationAddress,
        'destinationLat': destinationLat,
        'destinationLng': destinationLng,
        'createdAt': FieldValue.serverTimestamp(),
        'fullName': fullNameController.text.trim(),
        'phone': phoneController.text.trim(),
        'carType': carTypeController.text.trim(),
        'problem': finalProblem,
        'problemSelection': selectedProblem,
        'description': descriptionController.text.trim(),
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('latest_request_id', docRef.id);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ClientRequestStatusPage(
            requestId: docRef.id,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
        ),
      );
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Colors.deepPurple,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
    );
  }

  @override
  void dispose() {
    fullNameController.dispose();
    phoneController.dispose();
    carTypeController.dispose();
    descriptionController.dispose();
    customProblemController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.grey.shade100,
          centerTitle: true,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _isSubmitting ? null : () => Navigator.pop(context),
              child: Ink(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.deepPurple,
                  size: 20,
                ),
              ),
            ),
          ),
          title: const Text(
            'Request Assistance',
            style: TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _isSubmitting,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Colors.deepPurple, Colors.purple],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurple.withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Need towing assistance?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Fill in the details below and choose the destination where your vehicle should be towed.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: fullNameController,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            label: 'Full Name',
                            icon: Icons.person_outline,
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
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            label: 'Phone Number',
                            icon: Icons.phone_outlined,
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
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            label: 'Car Type',
                            icon: Icons.directions_car_outlined,
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: selectedProblem,
                          decoration: _inputDecoration(
                            label: 'Problem Type',
                            icon: Icons.build_outlined,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          items: problemTypes.map((problem) {
                            return DropdownMenuItem<String>(
                              value: problem,
                              child: Text(problem),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              selectedProblem = value;
                              if (selectedProblem != customProblemValue) {
                                customProblemController.clear();
                              }
                            });
                          },
                        ),
                        if (selectedProblem == customProblemValue) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: customProblemController,
                            textInputAction: TextInputAction.next,
                            decoration: _inputDecoration(
                              label: 'Write your problem',
                              icon: Icons.edit_note_outlined,
                            ),
                            validator: (value) {
                              if (selectedProblem == customProblemValue &&
                                  (value == null || value.trim().isEmpty)) {
                                return 'Enter the problem type';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: descriptionController,
                          maxLines: 4,
                          decoration: _inputDecoration(
                            label: 'Description',
                            icon: Icons.notes_outlined,
                          ),
                        ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: _pickDestination,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.flag_outlined,
                                  color: Colors.deepPurple,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    destinationAddress ?? 'Select destination',
                                    style: TextStyle(
                                      color: destinationAddress == null
                                          ? Colors.grey.shade700
                                          : Colors.black87,
                                      fontSize: 15,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.chevron_right,
                                  color: Colors.deepPurple,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : submitRequest,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              disabledBackgroundColor:
                                  Colors.deepPurple.withValues(alpha: 0.5),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              elevation: 0,
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Send Request',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Colors.orange,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Press Send Request once only. The button will lock automatically while your request is being created.',
                                  style: TextStyle(
                                    color: Colors.black87,
                                    fontSize: 13,
                                    height: 1.35,
                                  ),
                                ),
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
          ),
        ),
      ),
    );
  }
}