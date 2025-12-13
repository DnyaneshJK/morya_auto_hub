import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/register_screen.dart';
import 'package:morya_cars/screens/verify_otp_screen.dart';
import 'package:flutter/services.dart';

class RequestOtpScreen extends StatefulWidget {
  final String? mobile; // optional — passed from RegisterScreen
  const RequestOtpScreen({super.key, this.mobile});

  @override
  State<RequestOtpScreen> createState() => _RequestOtpScreenState();
}

class _RequestOtpScreenState extends State<RequestOtpScreen> {
  final TextEditingController mobileController = TextEditingController();
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    // Autofill mobile number if passed from RegisterScreen
    if (widget.mobile != null && widget.mobile!.isNotEmpty) {
      mobileController.text = widget.mobile!;
    }
  }

  Future<void> sendOtp() async {
    final mobile = mobileController.text.trim();

    if (mobile.isEmpty || mobile.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit mobile number'),
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    final url = Uri.parse('https://mobileapp.moryacars.in/api/v1/send-otp');

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'mobile': mobile}),
      );

      debugPrint('send-otp status: ${response.statusCode}');
      debugPrint('send-otp body: ${response.body}');

      // -------------------------------------------------
      // 🔥 HANDLE 429 COOLDOWN RESPONSE (IMPORTANT FIX)
      // -------------------------------------------------
      if (response.statusCode == 429) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "You have already requested an OTP.\nPlease wait 2 minutes before requesting again.",
              style: TextStyle(fontSize: 15),
            ),
            duration: Duration(seconds: 4),
          ),
        );
        setState(() => isLoading = false);
        return;
      }

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success') {
          final otp = data['data']?['otp'];

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'OTP sent successfully${otp != null ? " (Testing OTP: $otp)" : ""}',
              ),
            ),
          );

          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => VerifyOtpScreen(mobile: mobile)),
          );
        } else {
          final message = data['message']?.toString() ?? "Failed to send OTP";
          final lower = message.toLowerCase();

          // ---------------------------------------------
          // 🔥 HANDLE COOLDOWN MESSAGES FROM BACKEND (200)
          // ---------------------------------------------
          bool isCooldown =
              lower.contains("recently") ||
              lower.contains("too many") ||
              (lower.contains("wait") && lower.contains("again")) ||
              lower.contains("try again") ||
              lower.contains("cooldown") ||
              lower.contains("limit") ||
              lower.contains("minutes") ||
              lower.contains("resend");

          if (isCooldown) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "OTP request limit reached.\nPlease wait 2 minutes before requesting again.",
                  style: TextStyle(fontSize: 15),
                ),
                duration: Duration(seconds: 4),
              ),
            );
          } else {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
          }
        }
      } else {
        // ---------------------------------------------
        // OTHER 4xx/5xx ERRORS
        // ---------------------------------------------
        final errorText = response.body.isNotEmpty
            ? response.body
            : 'Server error ${response.statusCode}';

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $errorText')));
      }
    } catch (e, st) {
      debugPrint('send-otp exception: $e\n$st');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Network error: $e')));
    } finally {
      setState(() => isLoading = false);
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
            child: SingleChildScrollView(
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
                    "Welcome Back 👋",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    "Login or verify your number",
                    style: TextStyle(fontSize: 18, color: Colors.white70),
                  ),

                  const SizedBox(height: 40),

                  const Text(
                    "Mobile Number",
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 8),

                  // -----------------------------------
                  // MOBILE INPUT FIELD (10-DIGIT ONLY)
                  // -----------------------------------
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      border: Border.all(color: Colors.white70),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextField(
                      controller: mobileController,
                      keyboardType: TextInputType.number,
                      maxLength: 10,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        counterText: "",
                        hintText: "Enter your mobile number",
                        hintStyle: TextStyle(color: Colors.white54),
                        prefixIcon: Icon(
                          Icons.phone_outlined,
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
                      onPressed: isLoading ? null : sendOtp,
                      child: isLoading
                          ? const CircularProgressIndicator(color: Colors.black)
                          : const Text(
                              "Get OTP",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        ),
                        child: const Text(
                          "Create one",
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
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
