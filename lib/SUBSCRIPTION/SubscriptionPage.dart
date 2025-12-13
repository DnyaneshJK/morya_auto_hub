// lib/screens/subscription_page.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  static const Color accentColor = Color.fromARGB(255, 209, 166, 26);
  static const Color bodyTextColor = Color(0xFF5E544B);

  List<dynamic> plans = [];
  bool loading = true;
  bool isSubscribing = false; // prevent double tap
  int? activePlanId;

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1/subscription";

  @override
  void initState() {
    super.initState();
    loadPage();
  }

  Future<void> loadPage() async {
    try {
      await getActiveSubscription();
      await getPlans();
    } catch (_) {}
  }

  // ---------------------------------------------------
  // 1️⃣ GET ACTIVE SUBSCRIPTION (PRODUCTION SAFE)
  // ---------------------------------------------------
  Future<void> getActiveSubscription() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? userId = prefs.getInt("user_id");

    if (userId == null) return;

    final url = Uri.parse("$baseUrl/active/$userId");

    try {
      final response = await http
          .get(url)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) return;

      final json = jsonDecode(response.body);

      if (json is Map &&
          json["status"] == true &&
          json["data"] != null &&
          json["data"]["plan_id"] != null) {
        activePlanId = json["data"]["plan_id"];
        await prefs.setInt("active_plan_id", activePlanId!);
      } else {
        activePlanId = null;
        prefs.remove("active_plan_id");
      }

      setState(() {});
    } on SocketException {
      debugPrint("No Internet Connection");
    } on TimeoutException {
      debugPrint("Active subscription request timed out");
    } catch (e) {
      debugPrint("ACTIVE SUBSCRIPTION ERROR ➜ $e");
    }
  }

  // ---------------------------------------------------
  // 2️⃣ GET ALL PLANS (PRODUCTION SAFE)
  // ---------------------------------------------------
  Future<void> getPlans() async {
    final url = Uri.parse("$baseUrl/plans");

    try {
      final response = await http
          .get(url)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        loading = false;
        setState(() {});
        return;
      }

      final json = jsonDecode(response.body);

      if (json is Map && json["status"] == true) {
        plans = json["data"] ?? [];
      }
    } on SocketException {
      debugPrint("No Internet Connection");
    } on TimeoutException {
      debugPrint("Get plans request timed out");
    } catch (e) {
      debugPrint("GET PLANS ERROR ➜ $e");
    }

    loading = false;
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------
  // 3️⃣ SUBSCRIBE USER (PRODUCTION SAFE)
  // ---------------------------------------------------
  Future<void> subscribeUser(int planId) async {
    if (isSubscribing) return; // prevent double taps
    isSubscribing = true;

    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? userId = prefs.getInt("user_id");

    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("User not logged in")));
      isSubscribing = false;
      return;
    }

    final url = Uri.parse("$baseUrl/subscribe");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
            },
            body: jsonEncode({"user_id": userId, "plan_id": planId}),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Something went wrong")),
        );
        isSubscribing = false;
        return;
      }

      final json = jsonDecode(response.body);

      if (json is Map && json["status"] == true) {
        await prefs.setInt("active_plan_id", planId);
        activePlanId = planId;

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(json["message"] ?? "Subscription Activated")),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(json["message"] ?? "Subscription Failed")),
          );
        }
      }

      if (mounted) setState(() {});
    } on SocketException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No internet connection")),
      );
    } on TimeoutException {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Request timed out")),
      );
    } catch (e) {
      debugPrint("SUBSCRIBE USER ERROR ➜ $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Unexpected error occurred")),
      );
    }

    isSubscribing = false;
  }

  // ---------------------------------------------------
  // UI BELOW (UNCHANGED)
  // ---------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: accentColor,
        title: const Text(
          "Subscription",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: accentColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _headerCard(),
                  const SizedBox(height: 20),
                  const Text(
                    "Choose Your Plan",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: bodyTextColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...plans.map((p) {
                    return _planCard(
                      id: p["id"],
                      title: p["name"] ?? "Plan",
                      price: "₹${double.tryParse(p["price"] ?? "0")?.toInt() ?? 0}",
                      description: p["features"] ?? "",
                      highlight: p["id"] == activePlanId,
                    );
                  }).toList(),
                ],
              ),
            ),
    );
  }

  Widget _headerCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentColor, const Color(0xFFFFE066)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Unlock Premium Access",
            style: TextStyle(
              color: bodyTextColor,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 10),
          Text(
            "Subscribe to view seller contact details, unlock auctions, and get priority support.",
            style: TextStyle(
              color: Color.fromARGB(255, 69, 67, 61),
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard({
    required int id,
    required String title,
    required String price,
    required String description,
    required bool highlight,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: highlight ? Border.all(color: accentColor, width: 2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  price,
                  style: const TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: const TextStyle(color: bodyTextColor, fontSize: 15),
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed:
                  highlight ? null : () => subscribeUser(id),
              style: ElevatedButton.styleFrom(
                backgroundColor: highlight ? Colors.grey : accentColor,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                highlight ? "Active Plan" : "Subscribe Now",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
