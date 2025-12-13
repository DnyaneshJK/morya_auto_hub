// lib/SELL_CARS/car_features_upload.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'add_images_upload.dart';

class CarFeaturesUpload extends StatefulWidget {
  final int listingId;
  final String baseUrl;
  final Color bgBeige;
  final Color accent;

  const CarFeaturesUpload({
    super.key,
    required this.listingId,
    required this.baseUrl,
    required this.bgBeige,
    required this.accent,
  });

  @override
  State<CarFeaturesUpload> createState() => _CarFeaturesUploadState();
}

class _CarFeaturesUploadState extends State<CarFeaturesUpload> {
  // YOUR EXACT BACKEND COLUMNS → MAPPED TO FRONTEND LABELS
  final Map<String, String> featureMap = {
    "Sunroof": "has_sunroof",
    "Navigation": "has_navigation",
    "Parking Sensor": "has_parking_sensor",
    "Reverse Camera": "has_reverse_camera",
    "Airbags": "has_airbags",
    "ABS": "has_abs",
    "ESP": "has_esp",
  };

  // track checkbox selections
  Map<String, int> selectedValues = {};

  @override
  void initState() {
    super.initState();

    // initialize all features = 0
    selectedValues = {for (var label in featureMap.keys) label: 0};
  }

  // -------------------------
  // SAVE SELECTED FEATURES
  // -------------------------
  Future<void> _submitSelectedFeatures() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? "";

    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Login required"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // convert frontend names into backend field names
    final Map<String, dynamic> payload = {};

    selectedValues.forEach((label, value) {
      final columnName = featureMap[label]; // backend field name
      payload[columnName!] = value; // assign 1 or 0
    });

    try {
      final url = Uri.parse(
        "${widget.baseUrl}/car-listings/${widget.listingId}",
      );

      final resp = await http.put(
        url,
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      if (resp.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Features saved!"),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AddImagesUpload(
              listingId: widget.listingId,
              baseUrl: widget.baseUrl,
              bgBeige: widget.bgBeige,
              accent: widget.accent,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed: ${resp.statusCode} → ${resp.body}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  // -------------------------
  // UI
  // -------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.bgBeige,
      appBar: AppBar(
        title: const Text("Select Car Features"),
        backgroundColor: widget.accent,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: featureMap.keys.map((label) {
                    return CheckboxListTile(
                      value: selectedValues[label] == 1,
                      onChanged: (bool? newValue) {
                        setState(() {
                          selectedValues[label] = newValue! ? 1 : 0;
                        });
                      },
                      title: Text(
                        label,
                        style: TextStyle(color: Colors.brown[900]),
                      ),
                      activeColor: widget.accent,
                    );
                  }).toList(),
                ),
              ),

              // SAVE BUTTON
              ElevatedButton(
                onPressed: _submitSelectedFeatures,
                style: ElevatedButton.styleFrom(backgroundColor: widget.accent),
                child: const Text(
                  "Save Features & Continue",
                  style: TextStyle(color: Colors.white),
                ),
              ),

              const SizedBox(height: 12),

              // SKIP BUTTON
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddImagesUpload(
                        listingId: widget.listingId,
                        baseUrl: widget.baseUrl,
                        bgBeige: widget.bgBeige,
                        accent: widget.accent,
                      ),
                    ),
                  );
                },
                child: Text("Skip", style: TextStyle(color: widget.accent)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
