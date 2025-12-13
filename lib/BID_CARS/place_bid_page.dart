import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PlaceBidPage extends StatefulWidget {
  final int auctionId; // used for bidding
  final int carListingId; // used ONLY for images
  final double currentBid;

  const PlaceBidPage({
    super.key,
    required this.auctionId,
    required this.carListingId,
    required this.currentBid,
  });

  @override
  State<PlaceBidPage> createState() => _PlaceBidPageState();
}

class _PlaceBidPageState extends State<PlaceBidPage> {
  final PageController _pageController = PageController();
  final TextEditingController _bidController = TextEditingController();

  int _currentPage = 0;
  double highestBid = 0;
  bool isSubmitting = false;

  // image array loaded from backend
  List<dynamic> carImages = [];
  bool loadingImages = true;

  // bid history
  List<Map<String, dynamic>> bidHistory = [];

  final double minIncrement = 500;
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  @override
  void initState() {
    super.initState();

    highestBid = widget.currentBid;
    bidHistory.add({"name": "Starting Bid", "amount": widget.currentBid});

    _loadImages(); // load REAL images for the car
  }

  // ----------------------------------------------------------
  // FETCH CAR IMAGES USING carListingId
  // ----------------------------------------------------------
  Future<void> _loadImages() async {
    final url = Uri.parse("$baseUrl/car-listings/${widget.carListingId}");

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded["data"];

        setState(() {
          carImages = data["images"] ?? [];
          loadingImages = false;
        });
      } else {
        loadingImages = false;
        setState(() {});
      }
    } catch (e) {
      loadingImages = false;
      setState(() {});
    }
  }

  // ----------------------------------------------------------
  // SUBMIT BID (POST /auctions/{auctionId}/bid)
  // ----------------------------------------------------------
  Future<void> _submitBid() async {
    if (isSubmitting) return;

    final bidValue = double.tryParse(_bidController.text);
    if (bidValue == null) {
      return _error("Please enter a valid bid amount");
    }

    if (bidValue < highestBid + minIncrement) {
      return _error(
        "Minimum bid allowed is ₹${(highestBid + minIncrement).toStringAsFixed(0)}",
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    if (token == null) {
      return _error("You must be logged in to place a bid");
    }

    setState(() => isSubmitting = true);

    final url = Uri.parse("$baseUrl/auctions/${widget.auctionId}/bid");

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Authorization": "Bearer $token",
              "Content-Type": "application/json",
            },
            body: jsonEncode({"amount": bidValue}),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);

        if (json["status"] == true) {
          setState(() {
            highestBid = bidValue;
            bidHistory.insert(0, {"name": "You", "amount": bidValue});
            _bidController.clear();
          });

          _showSuccess(json["message"] ?? "Bid placed successfully!");

          Navigator.pop(context, highestBid);
        } else {
          _error(json["message"] ?? "Bid failed");
        }
      } else {
        _error("Bid failed (Code ${response.statusCode})");
      }
    } on TimeoutException {
      _error("Request timed out. Try again.");
    } on SocketException {
      _error("No internet connection.");
    } catch (e) {
      _error("Unexpected error: $e");
    }

    if (mounted) setState(() => isSubmitting = false);
  }

  // ----------------------------------------------------------
  // ERROR + SUCCESS HELPERS
  // ----------------------------------------------------------
  void _error(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.green));
  }

  // ----------------------------------------------------------
  // UI
  // ----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF5A4632)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Place Your Bid",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _carousel(),
            const SizedBox(height: 20),

            const Text(
              "Current Highest Bid",
              style: TextStyle(color: Colors.black54, fontSize: 14),
            ),
            const SizedBox(height: 5),

            Text(
              "₹ ${highestBid.toStringAsFixed(0)}",
              style: TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 20),

            _bidHistorySection(),
            const SizedBox(height: 20),

            _bidInput(),
            const SizedBox(height: 25),

            _submitBidButton(),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // CAROUSEL
  // ----------------------------------------------------------
  Widget _carousel() {
    return Container(
      height: 230,
      decoration: BoxDecoration(
        color: const Color(0xFF5A4632).withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: PageView.builder(
        controller: _pageController,
        itemCount: loadingImages ? 1 : carImages.length,
        onPageChanged: (i) => setState(() => _currentPage = i),
        itemBuilder: (_, index) {
          if (loadingImages) {
            return const Center(child: CircularProgressIndicator());
          }

          if (carImages.isEmpty) {
            return const Center(
              child: Icon(Icons.image_not_supported, size: 50),
            );
          }

          final imgUrl =
              "https://mobileapp.moryacars.in/storage/${carImages[index]["image_path"]}";

          return ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              imgUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Center(child: Icon(Icons.broken_image, size: 40)),
            ),
          );
        },
      ),
    );
  }

  // ----------------------------------------------------------
  Widget _bidHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Bid History",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),

        SizedBox(
          height: 150,
          child: ListView.builder(
            itemCount: bidHistory.length,
            itemBuilder: (_, i) {
              final entry = bidHistory[i];

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      entry["name"],
                      style: const TextStyle(
                        color: Color(0xFF5A4632),
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      "₹ ${entry["amount"].toStringAsFixed(0)}",
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  Widget _bidInput() {
    return TextField(
      controller: _bidController,
      keyboardType: TextInputType.number,
      style: const TextStyle(fontSize: 18),
      decoration: InputDecoration(
        hintText:
            "Enter at least ₹ ${(highestBid + minIncrement).toStringAsFixed(0)}",
        prefixText: "₹ ",
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  Widget _submitBidButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isSubmitting ? null : _submitBid,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: isSubmitting
            ? const CircularProgressIndicator(color: Colors.black)
            : const Text(
                "PLACE BID",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
      ),
    );
  }
}
