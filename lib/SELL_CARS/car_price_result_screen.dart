// lib/car_price_result_screen.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/BID_CARS/bid_listed_car_page.dart';
import 'package:morya_cars/BID_CARS/bid_now.dart' as bid;
import 'package:video_player/video_player.dart';
import 'sell_listed_car_page.dart' as sell;
import 'package:morya_cars/theme/app_theme.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:morya_cars/screens/auth_manager.dart';
import 'package:http_parser/http_parser.dart';

class CarPriceResultScreen extends StatefulWidget {
  final int carId;
  final String sellTiming;

  const CarPriceResultScreen({
    super.key,
    required this.carId,
    required this.sellTiming,
  });

  @override
  State<CarPriceResultScreen> createState() => _CarPriceResultScreenState();
}

class _CarPriceResultScreenState extends State<CarPriceResultScreen> {
  Map<String, dynamic>? carData;
  bool isLoading = true;
  int _currentPage = 0;
  bool _isPredicting = false;
  bool _isSelling = false;
  final PageController _pageController = PageController();
  late final TextEditingController priceController;

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  // Your provided key (you asked to use this). Note: this is for the GenerativeModel only.
  static const String _apiKey = 'AIzaSyCTQq84Nph_-4NVgwpRDkk88iFZM0fBvZY';

  final _aiService = GenerativeModel(
    model: 'gemini-2.0-flash',
    apiKey: _apiKey,
  );

  @override
  void initState() {
    super.initState();
    priceController = TextEditingController();
    fetchCarDetails();
  }

  Future<void> fetchCarDetails() async {
    setState(() => isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/car-listings/${widget.carId}'),
        headers: {"Accept": "application/json"},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          carData = data['data'];
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
        debugPrint(
          'fetchCarDetails failed: ${response.statusCode} ${response.body}',
        );
      }
    } catch (e) {
      debugPrint("Error fetching car details: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> _predictPrice() async {
    if (carData == null) return;
    setState(() => _isPredicting = true);

    final query =
        """
You are an expert Indian used-car valuer. Estimate the resale price for this car.

Model: ${carData!['make']} ${carData!['model']}
Year: ${carData!['year']}
Fuel: ${carData!['fuel_type']}
Transmission: ${carData!['transmission']}
KM Driven: ${carData!['km_driven']}
Owner: ${carData!['owner_count']}
City: ${carData!['registration_city']}
Condition: Excellent

Return INR range like ₹X–₹Y lakh only.
""";

    try {
      final response = await _aiService.generateContent([Content.text(query)]);
      final raw = response.text ?? '';
      final cleaned = raw
          .replaceAll(RegExp(r'[^₹0-9\-\–\sLlakhscr]+'), '')
          .trim();
      setState(() {
        priceController.text = cleaned.isNotEmpty
            ? cleaned
            : 'Price not available';
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('AI Error: $e')));
    } finally {
      setState(() => _isPredicting = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    priceController.dispose();
    super.dispose();
  }

  /// Build payload for creating a listing.
  /// This uses fields from carData when available and the user-entered price.
  Map<String, dynamic> _buildListingPayload() {
    final Map<String, dynamic> payload = {};

    if (carData != null) {
      if (carData!['make_id'] != null) payload['make_id'] = carData!['make_id'];
      if (carData!['model_id'] != null)
        payload['model_id'] = carData!['model_id'];

      if (carData!['make'] != null)
        payload['make'] = carData!['make'].toString();
      if (carData!['model'] != null)
        payload['model'] = carData!['model'].toString();
      if (carData!['registration_number'] != null)
        payload['registration_number'] = carData!['registration_number']
            .toString();
      if (carData!['km_driven'] != null)
        payload['km_driven'] =
            int.tryParse(carData!['km_driven'].toString()) ?? 0;
      if (carData!['year'] != null)
        payload['year'] = int.tryParse(carData!['year'].toString()) ?? 0;
      if (carData!['fuel_type'] != null)
        payload['fuel_type'] = carData!['fuel_type'];
      if (carData!['transmission'] != null)
        payload['transmission'] = carData!['transmission'];
      if (carData!['owner_count'] != null)
        payload['owner_count'] =
            int.tryParse(carData!['owner_count'].toString()) ?? null;
      if (carData!['registration_city'] != null)
        payload['registration_city'] = carData!['registration_city'];
      if (carData!['description'] != null)
        payload['description'] = carData!['description'];
    }

    // parse expected price from user input (allow non-numeric in input)
    final rawPrice = priceController.text.trim();
    final digitsOnly = rawPrice.replaceAll(RegExp(r'[^0-9]'), '');
    final intPrice = int.tryParse(digitsOnly) ?? 0;
    payload['expected_price'] = intPrice;
    payload['price'] = intPrice;

    payload['sell_timing'] = widget.sellTiming;

    // If user info present in carData include it; else backend may infer from token
    if (carData != null && carData!['user_id'] != null) {
      payload['user_id'] = carData!['user_id'];
    }

    return payload;
  }

  /// Upload local images to the created listing.
  /// The backend endpoint used: POST /car-images/{listingId}
  /// If there are no local file paths provided, this function skips uploading.
  Future<bool> _uploadCarImages(
    int listingId,
    List<String>? localPaths,
    String token,
  ) async {
    if (localPaths == null || localPaths.isEmpty) return false;

    final uri = Uri.parse('$baseUrl/car-images/$listingId');
    try {
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.headers['Accept'] = 'application/json';

      // Field name: try 'images[]' (common) and 'images' fallback
      for (var path in localPaths) {
        try {
          final file = File(path);
          if (!file.existsSync()) {
            debugPrint('Image file not found: $path');
            continue;
          }
          final mimeType = lookupMimeType(path) ?? 'application/octet-stream';
          final multipartFile = await http.MultipartFile.fromPath(
            'images[]',
            path,
            contentType: MediaType.parse(mimeType),
          );
          request.files.add(multipartFile);
        } catch (e) {
          debugPrint('Failed to attach file $path : $e');
        }
      }

      if (request.files.isEmpty) {
        debugPrint('No valid image files attached for upload.');
        return false;
      }

      final streamedResponse = await request.send();
      final resp = await http.Response.fromStream(streamedResponse);
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        return true;
      } else {
        debugPrint('Image upload failed: ${resp.statusCode} ${resp.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Exception in _uploadCarImages: $e');
      return false;
    }
  }

  // Small helper to get mime-type (we add a minimal inline function to avoid extra packages)
  String? lookupMimeType(String path) {
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'mp4':
        return 'video/mp4';
      default:
        return null;
    }
  }

  /// The main sell action:
  /// 1) Build payload
  /// 2) Send POST /car-listings with Authorization: Bearer <token>
  /// 3) If created, optionally upload local images using POST /car-images/{id}
  Future<void> _sellCar() async {
    if (_isSelling) return;
    setState(() => _isSelling = true);

    final token = await AuthManager.getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You must be logged in to sell a car."),
          backgroundColor: Colors.redAccent,
        ),
      );
      setState(() => _isSelling = false);
      return;
    }

    final payload = _buildListingPayload();
    final url = Uri.parse('$baseUrl/car-listings');

    try {
      final response = await http.post(
        url,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // parse created ID if present
        int? createdId;
        try {
          final body = jsonDecode(response.body);
          // many APIs return created object in data.id
          if (body is Map && body['data'] != null) {
            final d = body['data'];
            if (d is Map && d['id'] != null)
              createdId = d['id'] is int
                  ? d['id']
                  : int.tryParse(d['id'].toString());
          }
        } catch (_) {}

        // Try to upload images if there are local image paths in carData
        // Developers: store local image paths in carData['local_images'] when assembling listing
        bool imagesUploaded = false;
        if (createdId != null) {
          final localPaths = <String>[];
          // support multiple possible keys where you might have stored local image paths
          if (carData != null) {
            if (carData!['local_images'] is List) {
              (carData!['local_images'] as List).forEach((e) {
                if (e is String) localPaths.add(e);
              });
            }
            if (carData!['images_local_paths'] is List) {
              (carData!['images_local_paths'] as List).forEach((e) {
                if (e is String) localPaths.add(e);
              });
            }
            // fallback: if carData contains 'files' with local paths
            if (carData!['files'] is List) {
              (carData!['files'] as List).forEach((e) {
                if (e is String && e.startsWith('/')) localPaths.add(e);
              });
            }
          }

          if (localPaths.isNotEmpty) {
            imagesUploaded = await _uploadCarImages(
              createdId,
              localPaths,
              token,
            );
          } else {
            debugPrint(
              'No local images found to upload for created listing $createdId',
            );
          }
        } else {
          debugPrint(
            'Created listing id not found in response; skipping image upload.',
          );
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              imagesUploaded
                  ? "Listing created and images uploaded. Pending admin approval."
                  : "Listing created (images not uploaded). Pending admin approval.",
            ),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate to user's sell listings
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const sell.SellListedCarPage()),
        );
      } else {
        final body = response.body.isNotEmpty ? response.body : 'No body';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to create listing: ${response.statusCode} - $body',
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Network error: $e"),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      setState(() => _isSelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFEDE8D0),
        body: Center(child: CircularProgressIndicator(color: Colors.amber)),
      );
    }

    if (carData == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFEDE8D0),
        body: Center(
          child: Text(
            "No car data found",
            style: TextStyle(color: Colors.black87),
          ),
        ),
      );
    }

    final images = carData!['images'] ?? [];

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
          "Car Price Estimate",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMediaCarousel(images),
            const SizedBox(height: 10),
            if (images.length > 1) _buildPageIndicators(images.length),
            const SizedBox(height: 24),

            Text(
              "${carData!['make']} ${carData!['model']}",
              style: const TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),

            Text(
              carData!['registration_number'] ?? '',
              style: const TextStyle(color: Colors.black54, fontSize: 16),
            ),

            const SizedBox(height: 24),

            const Text(
              "Overview",
              style: TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),
            _buildOverviewGrid(),
            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _isPredicting ? null : _predictPrice,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isPredicting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.black,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        "Predict Price",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 30),

            const Text(
              "Set your price:",
              style: TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: priceController,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: "Enter price here...",
                hintStyle: const TextStyle(color: Colors.black45),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 30),

            // SELL CAR -> now wired to backend with Bearer token, and image upload if local paths exist
            _buildActionButton(
              text: _isSelling ? "PLEASE WAIT..." : "SELL CAR",
              bgColor: AppTheme.primaryColor,
              textColor: Colors.black,
              onPressed: _isSelling ? null : _sellCar,
            ),
            const SizedBox(height: 15),

            // AUCTION CAR (unchanged)
            _buildButton("AUCTION CAR", Colors.white, Colors.black),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String text,
    required Color bgColor,
    required Color textColor,
    VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildButton(String text, Color bgColor, Color textColor) {
    return _buildActionButton(
      text: text,
      bgColor: bgColor,
      textColor: textColor,
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("$text process started for car ID ${widget.carId}"),
            backgroundColor: AppTheme.primaryColor,
          ),
        );
      },
    );
  }

  Widget _buildMediaCarousel(List images) {
    if (images.isEmpty) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.black54,
            size: 50,
          ),
        ),
      );
    }

    return SizedBox(
      height: 230,
      child: PageView.builder(
        controller: _pageController,
        itemCount: images.length,
        onPageChanged: (index) => setState(() => _currentPage = index),
        itemBuilder: (context, index) {
          final imageUrl =
              "https://mobileapp.moryacars.in/storage/${images[index]['image_path']}";
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              imageUrl,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageIndicators(int count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 8,
          width: _currentPage == index ? 24 : 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: _currentPage == index
                ? AppTheme.primaryColor
                : Colors.black26,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  Widget _buildOverviewGrid() {
    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildInfoCard(
          Icons.speed_outlined,
          "KM Driven",
          carData!['km_driven'].toString(),
        ),
        _buildInfoCard(
          Icons.local_gas_station_outlined,
          "Fuel Type",
          carData!['fuel_type'],
        ),
        _buildInfoCard(
          Icons.settings_outlined,
          "Transmission",
          carData!['transmission'],
        ),
        _buildInfoCard(
          Icons.calendar_month_outlined,
          "Year",
          carData!['year'].toString(),
        ),
        _buildInfoCard(
          Icons.person_outline,
          "Owner Count",
          carData!['owner_count'].toString(),
        ),
        _buildInfoCard(
          Icons.location_on_outlined,
          "City",
          carData!['registration_city'],
        ),
      ],
    );
  }

  Widget _buildInfoCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 28),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF5A4632),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
