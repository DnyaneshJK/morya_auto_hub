import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'my_car_details_page.dart';

class MyCarPage extends StatefulWidget {
  const MyCarPage({super.key});

  @override
  State<MyCarPage> createState() => _MyCarPageState();
}

class _MyCarPageState extends State<MyCarPage> {
  List<dynamic> cars = [];
  bool loading = true;

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  @override
  void initState() {
    super.initState();
    fetchUserCars();
  }

  Future<void> fetchUserCars() async {
    final prefs = await SharedPreferences.getInstance();
    int? userId = prefs.getInt("user_id");

    if (userId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login again")));
      return;
    }

    final response = await http.get(
      Uri.parse("$baseUrl/car-listings/user/$userId"),
      headers: {"Accept": "application/json"},
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      setState(() {
        cars = decoded["data"] ?? [];
        loading = false;
      });
    } else {
      setState(() => loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Failed to load your cars")));
    }
  }

  // ⭐ Get primary image
  String? getPrimaryImage(dynamic car) {
    final imgs = car["images"] ?? [];

    if (imgs.isEmpty) return null;

    final primary = imgs.firstWhere(
      (e) => e["is_primary"] == 1,
      orElse: () => null,
    );

    if (primary != null) return primary["image_url"];

    return imgs[0]["image_url"];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // Beige background

      appBar: AppBar(
        backgroundColor: const Color(0xFFD4AF37), // FAINT GOLD
        elevation: 0,
        centerTitle: true,

        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),

        title: const Text(
          "My Cars",
          style: TextStyle(
            color: Colors.white, // White title
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: loading
          ? const Center(child: CircularProgressIndicator(color: Colors.black))
          : cars.isEmpty
          ? const Center(
              child: Text(
                "You have not uploaded any cars yet",
                style: TextStyle(fontSize: 16, color: Colors.black87),
              ),
            )
          : RefreshIndicator(
              color: Colors.black,
              backgroundColor: Colors.white,
              onRefresh: () async {
                await fetchUserCars();
              },
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: cars.length,
                itemBuilder: (context, index) {
                  final car = cars[index];
                  final imageUrl = getPrimaryImage(car);

                  return GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MyCarDetailsPage(carId: car["id"]),
                        ),
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(18),
                            ),
                            child: SizedBox(
                              height: 180,
                              width: double.infinity,
                              child: imageUrl != null
                                  ? Image.network(imageUrl, fit: BoxFit.cover)
                                  : Container(
                                      color: Colors.grey.shade300,
                                      child: const Icon(
                                        Icons.directions_car,
                                        size: 70,
                                        color: Colors.black54,
                                      ),
                                    ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  car["title"] ?? "Car Title",
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.currency_rupee,
                                      size: 18,
                                      color: Colors.black54,
                                    ),
                                    Text(
                                      formatPrice(car["price"]),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        color: Colors.black87,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.local_gas_station,
                                      size: 18,
                                      color: Colors.black45,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      car["fuel_type"] ?? "--",
                                      style: const TextStyle(
                                        color: Colors.black54,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.speed,
                                      size: 18,
                                      color: Colors.black45,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "${car["km_driven"]} km",
                                      style: const TextStyle(
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (car["status"]
                                                ?.toString()
                                                .toLowerCase() ==
                                            "pending")
                                        ? const Color(0xFFEDE8D0)
                                        : const Color(0xFFF4EBD0),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    car["status"] ?? "Unknown",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  String formatPrice(dynamic value) {
    if (value == null) return "--";

    double price = double.tryParse(value.toString()) ?? 0;

    // For Crore formatting
    if (price >= 10000000) {
      double crore = price / 10000000;
      if (crore == crore.roundToDouble()) {
        return "${crore.toInt()} Crore";
      } else {
        return "${crore.toStringAsFixed(1)} Crore";
      }
    }

    // For Lakh formatting
    if (price >= 100000) {
      double lakh = price / 100000;
      if (lakh == lakh.roundToDouble()) {
        return "${lakh.toInt()} Lakh";
      } else {
        return "${lakh.toStringAsFixed(1)} Lakh";
      }
    }

    // For Thousand formatting
    if (price >= 1000) {
      double thousand = price / 1000;
      if (thousand == thousand.roundToDouble()) {
        return "${thousand.toInt()} Thousand";
      } else {
        return "${thousand.toStringAsFixed(1)} Thousand";
      }
    }

    // For smaller numbers
    return price.toInt().toString();
  }
}
