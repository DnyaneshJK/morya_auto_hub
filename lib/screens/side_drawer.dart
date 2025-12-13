import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/screens/get_started_screen.dart';
import 'package:morya_cars/screens/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'package:morya_cars/screens/auth_manager.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';
import 'package:morya_cars/PURCHASE_HISTORY/booking_details_screen.dart';

class SideDrawer extends StatefulWidget {
  final String mobileNumber;
  final Function(String) onMobileNumberChanged;
  final void Function(int index) onBottomNaviItemTapped;

  const SideDrawer({
    super.key,
    required this.mobileNumber,
    required this.onMobileNumberChanged,
    required this.onBottomNaviItemTapped,
  });

  @override
  State<SideDrawer> createState() => _SideDrawerState();
}

class _SideDrawerState extends State<SideDrawer> {
  File? _profileImage;
  final ImagePicker _picker = ImagePicker();
  bool _isLoggingOut = false;

  Future<void> _pickProfileImage() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _profileImage = File(picked.path));
    }
  }

  void _editMobileNumber() {
    TextEditingController controller = TextEditingController(
      text: widget.mobileNumber,
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFEDE8D0),
        title: Text(
          "Edit Mobile Number",
          style: TextStyle(color: AppTheme.primaryColor),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          style: const TextStyle(color: Colors.black),
          decoration: InputDecoration(
            hintText: "Enter new number",
            hintStyle: const TextStyle(color: Colors.black45),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: AppTheme.primaryColor.withOpacity(0.6),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppTheme.primaryColor),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Cancel",
              style: TextStyle(color: Colors.black54),
            ),
          ),
          TextButton(
            onPressed: () {
              widget.onMobileNumberChanged(controller.text);
              Navigator.pop(context);
            },
            child: Text("Save", style: TextStyle(color: AppTheme.primaryColor)),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    setState(() => _isLoggingOut = true);

    final token = await AuthManager.getToken();
    if (token == null) {
      _navigateToLogin();
      return;
    }

    final response = await http.post(
      Uri.parse('https://mobileapp.moryacars.in/api/v1/logout'),
      headers: {HttpHeaders.authorizationHeader: 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      await AuthManager.clearToken();
      if (mounted) _navigateToLogin();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Logout failed. Try again."),
          backgroundColor: Colors.redAccent,
        ),
      );
    }

    setState(() => _isLoggingOut = false);
  }

  void _navigateToLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const SplashScreen(isFirstLaunch: false, isLoggedIn: false),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFFEDE8D0),
      child: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 40),

              // Profile
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 45,
                      backgroundColor: const Color(
                        0xFF5A4632,
                      ).withOpacity(0.15),
                      backgroundImage: _profileImage != null
                          ? FileImage(_profileImage!)
                          : const AssetImage('assets/profile_placeholder.png')
                                as ImageProvider,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _pickProfileImage,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppTheme.primaryColor,
                          child: const Icon(
                            Icons.edit,
                            size: 16,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              Center(
                child: Column(
                  children: [
                    const Text(
                      "Rahul",
                      style: TextStyle(
                        color: Color(0xFF5A4632),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "Buyer / Seller",
                      style: TextStyle(
                        color: const Color(0xFF5A4632).withOpacity(0.7),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              Divider(color: Colors.black26, thickness: 0.5),

              // Mobile
              ListTile(
                leading: Icon(Icons.phone, color: AppTheme.primaryColor),
                title: Text(
                  widget.mobileNumber,
                  style: const TextStyle(color: Colors.black),
                ),
                trailing: GestureDetector(
                  onTap: _editMobileNumber,
                  child: Icon(
                    Icons.edit,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
              ),

              Divider(color: Colors.black26, thickness: 0.5),

              // Menu Items
              _drawerItem(Icons.favorite_border, "Favourites", () {}),
              _drawerItem(Icons.payments_outlined, "Payments", () {}),
              _drawerItem(
                Icons.person_add_alt_1_outlined,
                "Tell your friends",
                () {},
              ),
              _drawerItem(Icons.info_outline, "Details sell/buy", () {
                Navigator.pop(context); // close drawer

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BookingProofsDetailsPage(
                      bookingId: 2, // <-- replace with REAL booking ID later
                    ),
                  ),
                );
              }),

              // TAB SWITCH
              _drawerItem(Icons.build_circle_outlined, "Services", () {
                widget.onBottomNaviItemTapped(1);
                Navigator.pop(context);
              }),

              // LOGOUT
              _drawerItem(
                Icons.logout,
                _isLoggingOut ? "Logging out..." : "Logout",
                _isLoggingOut ? () {} : _logout,
              ),

              const SizedBox(height: 30),
            ],
          ),

          // Close Button
          Positioned(
            top: 40,
            right: 10,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.black87, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(
        title,
        style: const TextStyle(color: Color(0xFF5A4632), fontSize: 15),
      ),
      onTap: onTap,
    );
  }
}
