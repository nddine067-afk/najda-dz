import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'driver_pending_approval_page.dart';

class DriverRegisterPage extends StatefulWidget {
  const DriverRegisterPage({super.key});

  @override
  State<DriverRegisterPage> createState() => _DriverRegisterPageState();
}

class _DriverRegisterPageState extends State<DriverRegisterPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController fullNameController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController wilayaController = TextEditingController();
  final TextEditingController truckTypeController = TextEditingController();
  final TextEditingController truckPlateController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();

  File? truckPhotoFile;
  File? documentsPhotoFile;

  bool _isLoading = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
Future<void> _saveLastApplicationUid(String uid) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('last_driver_application_uid', uid);
}
  Future<void> _pickTruckPhoto() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (picked == null) return;

      setState(() {
        truckPhotoFile = File(picked.path);
      });
    } catch (e) {
      _showSnackBar('Failed to pick truck photo');
    }
  }

  Future<void> _pickDocumentsPhoto() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (picked == null) return;

      setState(() {
        documentsPhotoFile = File(picked.path);
      });
    } catch (e) {
      _showSnackBar('Failed to pick documents photo');
    }
  }

  Future<bool> _isUsernameTaken(String username) async {
    final query = await FirebaseFirestore.instance
        .collection('users')
        .where('username', isEqualTo: username)
        .limit(1)
        .get();

    return query.docs.isNotEmpty;
  }

 Future<String> _uploadToCloudinary(File file) async {
  final url = Uri.parse(
    'https://api.cloudinary.com/v1_1/dcsozc5kj/image/upload',
  );

  final request = http.MultipartRequest('POST', url)
    ..fields['upload_preset'] = 'drivers_upload'
    ..files.add(
      await http.MultipartFile.fromPath('file', file.path),
    );

  final response = await request.send();

  if (response.statusCode == 200) {
    final resData = await response.stream.bytesToString();
    final data = json.decode(resData);
    return data['secure_url'];
  } else {
    throw Exception('Cloudinary upload failed');
  }
}

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (truckPhotoFile == null) {
      _showSnackBar('Please select a truck photo');
      return;
    }

    if (documentsPhotoFile == null) {
      _showSnackBar('Please select a documents photo');
      return;
    }

    final username = usernameController.text.trim().toLowerCase();
    final generatedEmail = '$username@driver.app';

    setState(() {
      _isLoading = true;
    });

    UserCredential? credential;

    try {
      final usernameTaken = await _isUsernameTaken(username);
      if (usernameTaken) {
        _showSnackBar('This username is already in use');
        return;
      }

      credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: generatedEmail,
        password: passwordController.text.trim(),
      );

      final uid = credential.user!.uid;

      final truckPhotoUrl = await _uploadToCloudinary(truckPhotoFile!);
final documentsPhotoUrl = await _uploadToCloudinary(documentsPhotoFile!);

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'role': 'driver',
        'approvalStatus': 'pending',
        'fullName': fullNameController.text.trim(),
        'username': username,
        'phone': phoneController.text.trim(),
        'wilaya': wilayaController.text.trim(),
        'truckType': truckTypeController.text.trim(),
        'truckPlate': truckPlateController.text.trim(),
        'email': generatedEmail,
        'truckPhotoUrl': truckPhotoUrl,
        'documentsPhotoUrl': documentsPhotoUrl,
        'createdAt': FieldValue.serverTimestamp(),
      });
await _saveLastApplicationUid(uid);
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const DriverPendingApprovalPage(),
        ),
        (_) => false,
      );
    } on FirebaseAuthException catch (e) {
      String message = 'Registration failed';

      if (e.code == 'email-already-in-use') {
        message = 'This username is already in use';
      } else if (e.code == 'weak-password') {
        message = 'Password is too weak';
      } else if (e.code == 'invalid-email') {
        message = 'Generated email is invalid';
      }

      _showSnackBar(message);
   } catch (e) {
  debugPrint('REGISTER ERROR: $e');

  if (credential?.user != null) {
    try {
      await credential!.user!.delete();
      debugPrint('Created auth user deleted after failure');
    } catch (deleteError) {
      debugPrint('Failed to delete auth user: $deleteError');
    }
  }

  _showSnackBar('Registration failed: $e');
} finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  InputDecoration _decoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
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
    );
  }

  Widget _imagePickerCard({
    required String title,
    required String subtitle,
    required File? file,
    required VoidCallback onTap,
    required IconData icon,
  }) {
    return InkWell(
      onTap: _isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.deepPurple),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    file == null ? subtitle : 'Image selected successfully',
                    style: TextStyle(
                      color: file == null
                          ? Colors.grey.shade700
                          : Colors.green.shade700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              file == null ? Icons.upload_file : Icons.check_circle,
              color: file == null ? Colors.deepPurple : Colors.green,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    fullNameController.dispose();
    usernameController.dispose();
    phoneController.dispose();
    wilayaController.dispose();
    truckTypeController.dispose();
    truckPlateController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Driver Registration'),
        backgroundColor: Colors.grey.shade100,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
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
                        'Create Driver Account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Submit your real driver information, truck details, and required photos for admin approval.',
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
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: fullNameController,
                          decoration: _decoration(
                            label: 'Full Name',
                            icon: Icons.person_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter full name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: usernameController,
                          decoration: _decoration(
                            label: 'Username',
                            icon: Icons.alternate_email,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter username';
                            }
                            if (value.trim().length < 4) {
                              return 'Username must be at least 4 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _decoration(
                            label: 'Phone',
                            icon: Icons.phone_outlined,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter phone';
                            }
                            if (value.trim().length < 8) {
                              return 'Enter valid phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: wilayaController,
                          decoration: _decoration(
                            label: 'Wilaya',
                            icon: Icons.map_outlined,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter wilaya';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: truckTypeController,
                          decoration: _decoration(
                            label: 'Truck Type',
                            icon: Icons.local_shipping_outlined,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter truck type';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: truckPlateController,
                          decoration: _decoration(
                            label: 'Truck Plate Number',
                            icon: Icons.pin_outlined,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter truck plate number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: passwordController,
                          obscureText: _hidePassword,
                          decoration: _decoration(
                            label: 'Password',
                            icon: Icons.lock_outline,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  _hidePassword = !_hidePassword;
                                });
                              },
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().length < 6) {
                              return 'Password must be at least 6 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: confirmPasswordController,
                          obscureText: _hideConfirmPassword,
                          decoration: _decoration(
                            label: 'Confirm Password',
                            icon: Icons.lock_reset_outlined,
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  _hideConfirmPassword =
                                      !_hideConfirmPassword;
                                });
                              },
                              icon: Icon(
                                _hideConfirmPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Confirm your password';
                            }
                            if (value.trim() != passwordController.text.trim()) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        _imagePickerCard(
                          title: 'Truck Photo',
                          subtitle:
                              'Upload one clear photo of your dépannage truck',
                          file: truckPhotoFile,
                          onTap: _pickTruckPhoto,
                          icon: Icons.local_shipping_outlined,
                        ),
                        const SizedBox(height: 12),
                        _imagePickerCard(
                          title: 'Documents Photo',
                          subtitle:
                              'Upload one clear photo of your driver/company documents',
                          file: documentsPhotoFile,
                          onTap: _pickDocumentsPhoto,
                          icon: Icons.description_outlined,
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _register,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Submit Registration',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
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
        ),
      ),
    );
  }
}