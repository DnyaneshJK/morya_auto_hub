// lib/screens/booking_proofs_details_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/PURCHASE_HISTORY/booking_car_view_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:intl/intl.dart';

class BookingProofsDetailsPage extends StatefulWidget {
  const BookingProofsDetailsPage({super.key, required this.bookingId});
  final int bookingId;

  @override
  State<BookingProofsDetailsPage> createState() =>
      _BookingProofsDetailsPageState();
}

class _BookingProofsDetailsPageState extends State<BookingProofsDetailsPage> {
  bool isLoading = true;
  String? error;

  List<dynamic> bookings = [];

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  @override
  void initState() {
    super.initState();
    _fetchBookings();
  }

  // Safe date formatter
  String formatDate(String? raw) {
    if (raw == null) return "--";
    try {
      // Try parsing common ISO formats
      final dt = DateTime.parse(raw);
      return DateFormat("dd MMM yyyy, hh:mm a").format(dt);
    } catch (e) {
      // If parse fails, return raw safely
      return raw;
    }
  }

  Future<void> _fetchBookings() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt("user_id");

      if (userId == null) {
        setState(() {
          error = "User not logged in";
          isLoading = false;
        });
        return;
      }

      final url = Uri.parse('$baseUrl/bookings/$userId');
      final resp = await http.get(url, headers: {"Accept": "application/json"});

      if (resp.statusCode == 200) {
        final jsonBody = jsonDecode(resp.body);

        if (jsonBody['data'] is List) {
          List data = List.from(jsonBody['data']);

          // Sort by created_at DESC (latest first).
          data.sort((a, b) {
            final da = DateTime.tryParse(a['created_at']?.toString() ?? '');
            final db = DateTime.tryParse(b['created_at']?.toString() ?? '');
            if (da == null && db == null) return 0;
            if (da == null) return 1;
            if (db == null) return -1;
            return db.compareTo(da);
          });

          setState(() {
            bookings = data;
            isLoading = false;
          });
        } else {
          setState(() {
            error = "Invalid response format";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          error = "Failed: ${resp.statusCode}";
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = "Error: $e";
        isLoading = false;
      });
    }
  }

  String _buildPublicUrl(String path) {
    if (path == null) return "";
    if (path.startsWith("http")) return path;
    if (path.startsWith("storage/")) {
      return "https://mobileapp.moryacars.in/$path";
    }
    return "https://mobileapp.moryacars.in/storage/$path";
  }

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Could not open file")));
    }
  }

  Widget _metaRow(String title, dynamic value) {
    final display = value == null ? "--" : value.toString();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF5A4632),
              ),
            ),
          ),
          Expanded(
            child: Text(display, style: const TextStyle(color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  Widget _buildProofs(List proofs) {
    final list = (proofs ?? []).cast<dynamic>();
    if (list.isEmpty) {
      return const Text(
        "No Proofs Uploaded",
        style: TextStyle(color: Colors.black54),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final raw = list[index]?.toString() ?? "";
        final url = _buildPublicUrl(raw);

        final isImage =
            raw.endsWith(".jpg") ||
            raw.endsWith(".jpeg") ||
            raw.endsWith(".png") ||
            raw.endsWith(".webp");

        return GestureDetector(
          onTap: () => _openUrl(url),
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.hardEdge,
            child: isImage
                ? Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image, size: 40),
                  )
                : const Center(
                    child: Icon(
                      Icons.insert_drive_file,
                      size: 35,
                      color: Colors.black54,
                    ),
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "My Bookings",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.brown))
          : error != null
          ? Center(
              child: Text(error!, style: const TextStyle(color: Colors.red)),
            )
          : bookings.isEmpty
          ? const Center(
              child: Text(
                "No bookings found",
                style: TextStyle(color: Colors.black54),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: bookings.map((b) {
                  // use safe getters
                  final carListingId = b['car_listing_id'] ?? '--';
                  final paymentMode = b['payment_mode'] ?? '--';
                  final paymentStatus = b['payment_status'] ?? '--';
                  final bookingStatus = b['booking_status'] ?? '--';
                  final createdAt = b['created_at']?.toString();
                  final updatedAt = b['updated_at']?.toString();
                  final proofs = List.from(b['payment_proofs'] ?? []);

                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BookingCarViewPage(
                            carId: carListingId is int
                                ? carListingId
                                : int.tryParse(carListingId.toString()) ?? 0,
                          ),
                        ),
                      );
                    },
                    child: Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 3,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ⭐ Booking Time (created_at)
                            _metaRow("Booking Time:", formatDate(createdAt)),

                            const SizedBox(height: 8),

                            // ⭐ Remaining meta rows
                            _metaRow("Pay Mode:", paymentMode),
                            _metaRow("Payment Status:", paymentStatus),
                            _metaRow("Booking Status:", bookingStatus),

                            const SizedBox(height: 12),

                            const Text(
                              "Proofs",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF5A4632),
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildProofs(proofs),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
    );
  }
}
