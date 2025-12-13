// lib/car_price_result_screen.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/BID_CARS/bid_listed_car_page.dart';
import 'package:morya_cars/BID_CARS/bid_now.dart' as bid;
import 'package:morya_cars/SELL_CARS/thank_you_auction_screen.dart';
import 'package:morya_cars/SELL_CARS/thank_you_sell_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'sell_listed_car_page.dart' as sell;
import 'package:morya_cars/theme/app_theme.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:morya_cars/screens/auth_manager.dart';
import 'package:http_parser/http_parser.dart';
import 'package:morya_cars/SUBSCRIPTION/SubscriptionPage.dart';

class CarPriceResultScreen extends StatefulWidget {
  final int carId;

  const CarPriceResultScreen({super.key, required this.carId});

  @override
  State<CarPriceResultScreen> createState() => _CarPriceResultScreenState();
}

class _CarPriceResultScreenState extends State<CarPriceResultScreen> {
  Map<String, dynamic>? carData;
  bool isLoading = true;
  bool _showAccuracyTip = false;
  int _currentPage = 0;
  bool _isPredicting = false;
  bool _isSelling = false;
  final PageController _pageController = PageController();
  final TextEditingController userSetPriceController = TextEditingController();
  late final TextEditingController priceController;

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  // NOTE: keep your actual key secure; this mirrors your earlier provided key.
  static const String _apiKey = 'AIzaSyDB6XfFUkzmr5IEAXNubKMz0c9gTvufdtE';

  late final GenerativeModel _aiService;

  @override
  void initState() {
    super.initState();
    priceController = TextEditingController();
    _aiService = GenerativeModel(model: 'gemini-2.0-flash', apiKey: _apiKey);
    fetchCarDetails();
  }

  @override
  void dispose() {
    _pageController.dispose();
    priceController.dispose();
    userSetPriceController.dispose();
    super.dispose();
  }

  // -----------------------
  // Utilities
  // -----------------------

  /// Convert a dynamic `is_primary` value (string/int/bool) into boolean primary flag.
  bool _isPrimary(dynamic v) {
    if (v == null) return false;
    if (v is int) return v == 1;
    if (v is bool) return v;
    final s = v.toString().toLowerCase();
    if (s == '1' || s == 'true' || s == 'yes') return true;
    return false;
  }

  /// Sort images: primary first, then the rest in original order (stable).
  List<Map<String, dynamic>> sortImages(List images) {
    // Defensive: convert to Map list
    final list = images
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
        .toList();

    // stable sort: keep relative order for non-primary
    list.sort((a, b) {
      final aPrimary = _isPrimary(a['is_primary']);
      final bPrimary = _isPrimary(b['is_primary']);
      if (aPrimary && !bPrimary) return -1;
      if (!aPrimary && bPrimary) return 1;
      return 0;
    });

    // debug print
    print("------ sortImages() RESULT ------");
    for (var i in list) {
      print("${i['image_path']} | is_primary = ${i['is_primary']}");
    }

    return list;
  }

  // -----------------------
  // Fetch & prepare data
  // -----------------------

  Future<void> fetchCarDetails() async {
    setState(() => isLoading = true);

    try {
      // 1️⃣ Fetch car info normally
      final response = await http.get(
        Uri.parse("$baseUrl/car-listings/${widget.carId}"),
        headers: {"Accept": "application/json"},
      );

      if (response.statusCode == 200) {
        carData = Map<String, dynamic>.from(jsonDecode(response.body)["data"]);

        // 2️⃣ Fetch images from NEW API (primary sorted)
        final imges = await fetchImages();
        carData!["images"] = imges;

        // 3️⃣ Ensure carousel jumps to primary index = 0
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) _pageController.jumpToPage(0);
        });
      }
    } catch (e) {
      print("❌ fetchCarDetails error: $e");
    }

    setState(() => isLoading = false);
  }

  Future<List<Map<String, dynamic>>> fetchImages() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    final url = Uri.parse("$baseUrl/car-images/${widget.carId}");
    print("🔎 FETCH IMAGES → $url");

    final response = await http.get(
      url,
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token", // ⭐ MUST ADD
      },
    );

    print("📌 STATUS: ${response.statusCode}");
    print("📌 BODY: ${response.body}");

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);

      if (decoded["data"] is List) {
        final imgs = List<Map<String, dynamic>>.from(decoded["data"]);

        // sort primary first
        imgs.sort((a, b) {
          int aP = a["is_primary"].toString() == "1" ? 1 : 0;
          int bP = b["is_primary"].toString() == "1" ? 1 : 0;
          return bP.compareTo(aP);
        });

        return imgs;
      }
    }

    return [];
  }

  // -----------------------
  // AI Price Prediction
  // -----------------------

  Future<void> _predictPrice() async {
    if (carData == null) return;

    setState(() => _isPredicting = true);

    final query =
        """
You are an expert Indian used-car valuer specializing in the Luxury (BMW, Mercedes, Audi, Volvo) segment. Your estimate must be strictly based on current, real-world Indian resale values.

## CONSTRAINTS
1. Luxury Car Rule: Depreciation must be applied. Do not quote ex-showroom price.
2. Mass Market Cap: If the model is not a confirmed luxury brand, the maximum price **cannot exceed** ₹30 lakh.
3. Output Format: Return only the predicted price range in Indian Rupees (INR), formatted exactly as: **₹X–₹Y lakh**.

## CAR DATA
Make: ${carData!['make']}
Model: ${carData!['model']}
Year: ${carData!['year']}
Fuel: ${carData!['fuel_type']}
Transmission: ${carData!['transmission']}
KM Driven: ${carData!['km_driven']}
Owner: ${carData!['owner_count']}
City: ${carData!['registration_city']}
Condition: Excellent
""";

    try {
      final response = await _aiService.generateContent([Content.text(query)]);
      final raw = response.text ?? "";

      final cleaned = raw
          .replaceAll(RegExp(r'[^₹0-9\-\–\sLlakhscr]+'), '')
          .trim();

      setState(() {
        priceController.text = cleaned.isNotEmpty
            ? cleaned
            : "Price not available";
      });

      // 🔥 Show accuracy tip in a Snackbar (auto disappears)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            "Click Predict Price again to get the more accurate estimate.",
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black),
          ),
          duration: Duration(seconds: 3),
          backgroundColor: Color(0xFFFFC107),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("AI Error: $e")));
    } finally {
      setState(() => _isPredicting = false);
    }
  }

  // -----------------------
  // Sell / Update listing
  // -----------------------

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

    final rawPrice = priceController.text.trim();
    final digitsOnly = rawPrice.replaceAll(RegExp(r'[^0-9]'), '');
    final intPrice = int.tryParse(digitsOnly) ?? 0;
    payload['expected_price'] = intPrice;
    payload['price'] = intPrice;

    if (carData != null && carData!['user_id'] != null) {
      payload['user_id'] = carData!['user_id'];
    }

    return payload;
  }

  Future<void> _sellCar() async {
    if (_isSelling) return;
    setState(() => _isSelling = true);

    final token = await AuthManager.getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please login first"),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _isSelling = false);
      return;
    }
    final rawPrice = userSetPriceController.text.trim();
    final cleanPrice = rawPrice.replaceAll(RegExp(r'[^0-9]'), '');
    final intPrice = int.tryParse(cleanPrice) ?? 0;

    final url = Uri.parse("$baseUrl/car-listings/${widget.carId}");
    final body = {"price": intPrice, "is_negotiable": true};

    try {
      final response = await http.put(
        url,
        headers: {
          "Authorization": "Bearer $token",
          "Accept": "application/json",
          "Content-Type": "application/json",
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const ThankYouSellScreen()),
          (route) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Failed to update: ${response.statusCode} → ${response.body}",
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Network error: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isSelling = false);
    }
  }
  // ------------------------------
  // FUNCTION TO CHECK SUBSCRIPTION
  // ------------------------------

  Future<bool> hasActiveSubscription() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? activePlanId = prefs.getInt("active_plan_id");
    return activePlanId != null;
  }

  // -------------------------------------------
  // Image upload helper (kept for completeness)
  // -------------------------------------------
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

  // -----------------------
  // UI Builders
  // -----------------------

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

    final images = List<Map<String, dynamic>>.from(carData!['images'] ?? []);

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
            // Media carousel + thumbnails
            _buildMediaWithThumbnails(images),
            const SizedBox(height: 10),
            if (images.length > 1) _buildPageIndicators(images.length),
            const SizedBox(height: 18),

            // Title / registration
            Text(
              "${carData!['make']} ${carData!['model']}",
              style: const TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              carData!['registration_number'] ?? '',
              style: const TextStyle(color: Colors.black54, fontSize: 16),
            ),

            const SizedBox(height: 20),

            const Text(
              "Overview",
              style: TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildOverviewGrid(),
            const SizedBox(height: 22),

            // Price predict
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
                          fontSize: 18,
                          color: Colors.black,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 18),

            // --------------------------
            //  Predicted Price (Read-Only)
            // --------------------------
            const Text(
              "Predicted Price:",
              style: TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            TextField(
              controller: priceController, // AI predicted price
              readOnly: true,
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: "Prediction will appear here...",
                hintStyle: const TextStyle(color: Colors.black45),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 6),
                  child: Icon(Icons.lightbulb_outline, color: Colors.amber),
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 0,
                  minHeight: 0,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: const Text(
                        "Important Disclaimer",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5A4632),
                        ),
                      ),
                      content: const Text(
                        "• The price shown is an automated estimate based on the details you have provided.\n\n"
                        "• Actual valuation may vary after a physical inspection.\n\n"
                        "• Important factors such as mechanical condition, interior quality, wear and tear, "
                        "service history, and overall vehicle health cannot be assessed digitally.\n\n"
                        "• Please consider this an indicative estimate, not the final price of your car.",
                        style: TextStyle(height: 1.5, color: Colors.black87),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            "OK",
                            style: TextStyle(
                              color: Color(0xFF5A4632),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_rate_rounded, color: Colors.red, size: 16),
                    SizedBox(width: 4),
                    Text(
                      "T&C applied",
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // --------------------------
            //  User Set Price (Editable)
            // --------------------------
            const Text(
              "Set your expected selling price:",
              style: TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),

            TextField(
              controller: userSetPriceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
              ],
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: "Enter price here...",
                hintStyle: const TextStyle(color: Colors.black45),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 6),
                  child: Text(
                    "₹",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 0,
                  minHeight: 0,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // --------------------------
            // SELL CAR BUTTON
            // --------------------------
            _buildActionButton(
              text: _isSelling ? "PLEASE WAIT..." : "SELL CAR",
              bgColor: AppTheme.primaryColor,
              textColor: Colors.black,
              onPressed: _isSelling
                  ? null
                  : () {
                      // Use USER price, not predicted price
                      final raw = userSetPriceController.text.trim();
                      if (raw.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Please enter your selling price."),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      _sellCar();
                    },
            ),

            const SizedBox(height: 12),
            _buildAuctionButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildAuctionButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () async {
          print("🔍 AUCTION BUTTON PRESSED — CAR ID: ${widget.carId}");

          bool allowed = await hasActiveSubscription();

          if (!allowed) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Please subscribe to use the auction feature."),
                backgroundColor: Colors.red,
              ),
            );

            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SubscriptionPage()),
            );
            return;
          }

          // ⭐ Get user price (same method as Sell button)
          final raw = userSetPriceController.text.trim();
          final clean = raw.replaceAll(RegExp(r'[^0-9]'), '');
          final int userPrice = int.tryParse(clean) ?? 0;

          print("💰 User Auction Price: $userPrice");

          // ⭐ Token
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString("token") ?? "";

          // ⭐ API URL
          final url = Uri.parse("$baseUrl/car-listings/${widget.carId}");

          // ⭐ Send FULL update (status + price)
          final body = {"auction_status": "requested", "price": userPrice};

          print("📌 PUT URL: $url");
          print("📌 TOKEN: $token");
          print("📌 Sending Body: ${jsonEncode(body)}");

          try {
            final response = await http.put(
              url,
              headers: {
                "Authorization": "Bearer $token",
                "Accept": "application/json",
                "Content-Type": "application/json",
              },
              body: jsonEncode(body),
            );
            if (response.statusCode == 200) {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(
                  builder: (_) => const ThankYouAuctionScreen(),
                ),
                (route) => false,
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    "Failed: ${response.statusCode} • ${response.body}",
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("Network error: $e"),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          "AUCTION CAR",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
        // Example hook: open bid or auction flows
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("$text process started for car ID ${widget.carId}"),
            backgroundColor: AppTheme.primaryColor,
          ),
        );
      },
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
          carData!['fuel_type'] ?? '--',
        ),
        _buildInfoCard(
          Icons.settings_outlined,
          "Transmission",
          carData!['transmission'] ?? '--',
        ),
        _buildInfoCard(
          Icons.calendar_month_outlined,
          "Year",
          carData!['year'].toString(),
        ),
        _buildInfoCard(
          Icons.person_outline,
          "Owner Count",
          carData!['owner_count']?.toString() ?? '--',
        ),
        _buildInfoCard(
          Icons.location_on_outlined,
          "City",
          carData!['registration_city'] ?? '--',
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

  // -----------------------
  // Media carousel + thumbnails
  // -----------------------

  Widget _buildMediaWithThumbnails(List<Map<String, dynamic>> images) {
    // Debug print current order
    print("------ CAROUSEL ORDER ------");
    for (var img in images) {
      print("${img['image_path']} | is_primary = ${img['is_primary']}");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMediaCarousel(images),
        const SizedBox(height: 8),
        if (images.isNotEmpty) _buildThumbnailStrip(images),
      ],
    );
  }

  _buildMediaCarousel(List images) {
    print("🔄 Carousel Order:");
    for (var img in images) {
      print("${img['image_path']} | primary=${img['is_primary']}");
    }

    if (images.isEmpty) {
      return Container(
        height: 230,
        alignment: Alignment.center,
        child: const Text("No images"),
      );
    }

    return SizedBox(
      height: 230,
      child: PageView.builder(
        controller: _pageController,
        itemCount: images.length,
        onPageChanged: (i) => setState(() => _currentPage = i),
        itemBuilder: (_, i) {
          final img = images[i];
          final url =
              "https://mobileapp.moryacars.in/storage/${img['image_path']}";

          return Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),

              // show badge on primary
              if (img["is_primary"].toString() == "1")
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      "PRIMARY",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _imageErrorWidget() {
    return Container(
      color: Colors.grey[200],
      child: const Center(
        child: Icon(Icons.broken_image, size: 48, color: Colors.black26),
      ),
    );
  }

  Widget _primaryBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        "PRIMARY",
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildThumbnailStrip(List<Map<String, dynamic>> images) {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = images[index];
          final imagePath = item['image_path']?.toString() ?? '';
          final imageUrl = imagePath.startsWith('http')
              ? imagePath
              : "https://mobileapp.moryacars.in/storage/$imagePath";

          final isPrimary = _isPrimary(item['is_primary']);

          return InkWell(
            onTap: () {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    imageUrl,
                    width: 100,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => _imageErrorWidget(),
                  ),
                ),
                if (isPrimary)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        "P",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      "${index + 1}",
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ],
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
}
