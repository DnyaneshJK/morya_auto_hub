import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';
import 'package:flutter/services.dart';

class VerifyOtpScreen extends StatefulWidget {
  final String mobile;
  const VerifyOtpScreen({super.key, required this.mobile});

  @override
  State<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends State<VerifyOtpScreen> {
  final TextEditingController otpController = TextEditingController();
  bool isLoading = false;

  @override
  void dispose() {
    otpController.dispose();
    super.dispose();
  }

  Future<void> verifyOtp() async {
    final otp = otpController.text.trim();
    if (otp.isEmpty || otp.length != 4) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter the 4-digit OTP')));
      return;
    }

    setState(() => isLoading = true);

    final url = Uri.parse('https://mobileapp.moryacars.in/api/v1/verify-otp');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'mobile': widget.mobile, 'otp': otp}),
      );

      debugPrint('verify-otp status: ${response.statusCode}');
      debugPrint('verify-otp body: ${response.body}');

      Map<String, dynamic>? data;
      try {
        data = json.decode(response.body) as Map<String, dynamic>;
      } catch (_) {
        debugPrint('⚠️ Failed to parse response JSON');
      }

      bool success = false;
      final statusValue = data?['status'];
      final successValue = data?['success'];

      if (statusValue is String && statusValue.toLowerCase() == 'success') {
        success = true;
      } else if (statusValue is bool && statusValue == true) {
        success = true;
      } else if (successValue is bool && successValue == true) {
        success = true;
      }

      if (success) {
        final prefs = await SharedPreferences.getInstance();

        // ✅ Extract token from backend response
        final token = data?['data']?['token'];

        if (token != null && token.toString().isNotEmpty) {
          await prefs.setString('token', token.toString());
          debugPrint("✅ Token saved to SharedPreferences: $token");
        } else {
          debugPrint("⚠️ No token found in response!");
        }
        // ✅ Extract user details (IMPORTANT)
        final user = data?['data']?['user'];
        if (user != null) {
          if (user['id'] != null) {
            await prefs.setInt('user_id', user['id']);
            debugPrint("✅ USER ID saved: ${user['id']}");
          }
          if (user['name'] != null) {
            await prefs.setString('user_name', user['name']);
          }
          if (user['email'] != null) {
            await prefs.setString('user_email', user['email']);
          }
          if (user['mobile'] != null) {
            await prefs.setString('user_mobile', user['mobile']);
          }
        }
        await prefs.setBool('isLoggedIn', true);
        await prefs.setBool('showSplashNextTime', false);
        await prefs.setBool('isFirstLaunch', false);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OTP Verified Successfully!')),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
          (route) => false,
        );
      } else {
       final message = data?['message']?.toString() ?? 'OTP verification failed';

if (message.toLowerCase().contains("wait") ||
    message.toLowerCase().contains("minute") ||
    message.toLowerCase().contains("resend")) {
  // Clean popup for cooldown
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        "You can request a new OTP only after 5 minutes.\nPlease wait and try again.",
        style: TextStyle(fontSize: 15),
      ),
      duration: Duration(seconds: 4),
    ),
  );
} else {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

      }
    } catch (e, st) {
      debugPrint('verify-otp exception: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Network error: $e')));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/bg2.png', fit: BoxFit.cover),
          Container(color: Colors.black.withOpacity(0.6)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      color: AppTheme.primaryColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    "Verify OTP",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Sent to ${widget.mobile}",
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 40),
                  const Text(
                    "Enter OTP",
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      border: Border.all(color: Colors.white70),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextField(
                      controller: otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [
                        FilteringTextInputFormatter
                            .digitsOnly, // 👉 only numbers allowed
                        LengthLimitingTextInputFormatter(
                          4,
                        ), // 👉 exactly 4 characters
                      ],
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: "Enter 4-digit OTP",
                        hintStyle: TextStyle(color: Colors.white54),
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: Colors.white54,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          vertical: 15,
                          horizontal: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      onPressed: isLoading ? null : verifyOtp,
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.black,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Verify & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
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
    );
  }
}
