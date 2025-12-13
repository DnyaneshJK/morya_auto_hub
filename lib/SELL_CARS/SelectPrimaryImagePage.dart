import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:morya_cars/SELL_CARS/car_price_result_screen.dart';

class SelectPrimaryImagePage extends StatefulWidget {
  final int carId;
  final String baseUrl;

  final Color accent;
  final Color bgBeige;

  const SelectPrimaryImagePage({
    super.key,
    required this.carId,
    required this.baseUrl,
    required this.accent,
    required this.bgBeige,
  });

  @override
  State<SelectPrimaryImagePage> createState() => _SelectPrimaryImagePageState();
}

class _SelectPrimaryImagePageState extends State<SelectPrimaryImagePage> {
  List images = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    fetchImages();
  }

  // 🔵 FETCH IMAGES
  Future<void> fetchImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token") ?? "";

      final url = Uri.parse("${widget.baseUrl}/car-images/${widget.carId}");
      print("🔵 FETCH IMAGES → $url");

      final response = await http.get(
        url,
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode != 200) {
        loading = false;
        setState(() {});
        return;
      }

      final decoded = jsonDecode(response.body);
      images = decoded["data"] ?? [];

      loading = false;
      setState(() {});
    } catch (e) {
      print("❌ ERROR FETCHING IMAGES → $e");
      loading = false;
      setState(() {});
    }
  }

  // ⭐ SET PRIMARY
  Future<void> setPrimary(int imageId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse(
      "${widget.baseUrl}/car-listings/${widget.carId}/images/$imageId/set-primary",
    );

    print("⭐ SET PRIMARY → $url");

    final resp = await http.post(
      url,
      headers: {"Authorization": "Bearer $token", "Accept": "application/json"},
    );

    if (resp.statusCode == 200) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => CarPriceResultScreen(carId: widget.carId),
        ),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Failed to set primary")));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: widget.bgBeige,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: widget.bgBeige,
      appBar: AppBar(
        backgroundColor: widget.accent,
        title: const Text(
          "Select Primary Image",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),

      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TITLE
            Text(
              "Choose the main display image for your car",
              style: TextStyle(
                color: widget.accent,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: images.isEmpty
                  ? const Center(
                      child: Text(
                        "No images found!",
                        style: TextStyle(fontSize: 18, color: Colors.black87),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.only(top: 8),
                      itemCount: images.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      itemBuilder: (_, index) {
                        final img = images[index];
                        final imageUrl =
                            "https://mobileapp.moryacars.in/storage/${img["image_path"]}";
                        final bool isPrimary = img["is_primary"] == 1;

                        return GestureDetector(
                          onTap: () => setPrimary(img["id"]),
                          child: Stack(
                            children: [
                              // IMAGE CARD
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.15),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: double.infinity,
                                  ),
                                ),
                              ),

                              // DARK GRADIENT OVERLAY
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        Colors.black.withOpacity(0.35),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // PRIMARY BADGE
                              if (isPrimary)
                                Positioned(
                                  top: 6,
                                  left: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade700,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      "PRIMARY",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),

                              // TAP TO SELECT LABEL
                              Positioned(
                                bottom: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    "Tap to select",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
