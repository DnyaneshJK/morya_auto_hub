// lib/SELL_CARS/car_features_upload.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'add_images_upload.dart';
import 'sell_timing_screen.dart';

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
  bool _loading = true;
  List<Map<String, dynamic>> _features = [];
  final Set<int> _selectedFeatureIds = {};

  @override
  void initState() {
    super.initState();
    _fetchFeatures();
  }

  Future<void> _fetchFeatures() async {
    setState(() => _loading = true);

    try {
      // We call GET /car-features/{listingId}
      final url = Uri.parse('${widget.baseUrl}/car-features/${widget.listingId}');
      final resp = await http.get(url, headers: {'Accept': 'application/json'});

      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body);
        // Expecting a list under data or top-level; try both defensively
        final list = j['data'] ?? j;
        if (list is List) {
          _features = List<Map<String, dynamic>>.from(list.map((e) => Map<String, dynamic>.from(e)));
        } else {
          _features = [];
        }
      } else {
        _features = [];
      }
    } catch (_) {
      _features = [];
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _submitSelectedFeatures() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Login required"), backgroundColor: Colors.red),
      );
      return;
    }

    // Prepare payload: an array of feature ids
    final payload = {"features": _selectedFeatureIds.toList()};

    try {
      // NOTE: The API to save selected features is not listed explicitly.
      // Common sensible endpoint: POST /car-listings/{id}/features
      final url = Uri.parse('${widget.baseUrl}/car-listings/${widget.listingId}/features');
      final resp = await http.post(
        url,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Features saved"), backgroundColor: Colors.green),
        );

        // After features saved, go to Add Images screen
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
          SnackBar(content: Text("Failed to save: ${resp.statusCode}"), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error saving features: $e"), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.bgBeige,
      appBar: AppBar(title: const Text("Select Features"), backgroundColor: widget.accent),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Expanded(
                      child: _features.isEmpty
                          ? Center(child: Text("No features available", style: TextStyle(color: widget.accent)))
                          : ListView.builder(
                              itemCount: _features.length,
                              itemBuilder: (context, idx) {
                                final f = _features[idx];
                                final id = f['id'] as int? ?? idx;
                                final name = f['feature_name'] ?? f['name'] ?? 'Feature ${idx + 1}';
                                final available = (f['is_available'] == 1 || f['is_available'] == true);
                                return CheckboxListTile(
                                  value: _selectedFeatureIds.contains(id),
                                  onChanged: available
                                      ? (val) {
                                          setState(() {
                                            if (val == true) {
                                              _selectedFeatureIds.add(id);
                                            } else {
                                              _selectedFeatureIds.remove(id);
                                            }
                                          });
                                        }
                                      : null,
                                  title: Text(name.toString(), style: TextStyle(color: Colors.brown[900])),
                                  subtitle: !available ? const Text("Not available") : null,
                                );
                              },
                            ),
                    ),
                    ElevatedButton(
                      onPressed: _selectedFeatureIds.isEmpty ? null : _submitSelectedFeatures,
                      style: ElevatedButton.styleFrom(backgroundColor: widget.accent),
                      child: const Text("Save Features & Upload Images"),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () {
                        // Skip features and go to images screen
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
                      child: Text("Skip features", style: TextStyle(color: widget.accent)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
