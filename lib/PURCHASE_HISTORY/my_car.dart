import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Cars"),
        backgroundColor: Colors.brown,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : cars.isEmpty
          ? const Center(
              child: Text(
                "You have not uploaded any cars yet",
                style: TextStyle(fontSize: 16),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: cars.length,
              itemBuilder: (context, index) {
                final car = cars[index];

                final imageUrl =
                    (car["images"] != null && car["images"].isNotEmpty)
                    ? car["images"][0]["image_url"]
                    : null;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 3,
                  child: ListTile(
                    leading: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: Colors.grey.shade200,
                      ),
                      child: imageUrl != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(imageUrl, fit: BoxFit.cover),
                            )
                          : const Icon(Icons.directions_car, size: 40),
                    ),
                    title: Text(
                      car["title"] ?? "Car Title",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Price: ₹${car["price"]}"),
                        Text("Fuel: ${car["fuel_type"]}"),
                        Text("KM: ${car["km_driven"]} km"),
                        Text("Status: ${car["status"]}"),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
