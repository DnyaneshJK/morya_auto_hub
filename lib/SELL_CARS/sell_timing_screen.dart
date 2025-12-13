import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/theme/app_theme.dart';
import 'car_price_result_screen.dart';

class SellTimingScreen extends StatefulWidget {
  final int carId;

  const SellTimingScreen({super.key, required this.carId});

  @override
  State<SellTimingScreen> createState() => _SellTimingScreenState();
}

class _SellTimingScreenState extends State<SellTimingScreen> {
  Map<String, dynamic>? carData;
  bool isLoading = true;
  String? selectedOption;
  int _currentPage = 0;
  final PageController _pageController = PageController();

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  final List<String> options = [
    "Immediately",
    "Within a month",
    "After a month",
    "Just checking price",
  ];

  @override
  void initState() {
    super.initState();
    fetchCarDetails();
  }

  Future<void> fetchCarDetails() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/car-listings/${widget.carId}'),
        headers: {"Accept": "application/json"},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final raw = data['data'];

        // ---- FIXED & CLEAN ----
        // Convert to list & sort with correct type safety
        if (raw['images'] != null && raw['images'] is List) {
          List<Map<String, dynamic>> imgs = List<Map<String, dynamic>>.from(
            raw['images'],
          );

          imgs.sort((a, b) {
            final ai = int.tryParse(a['is_primary'].toString()) ?? 0;
            final bi = int.tryParse(b['is_primary'].toString()) ?? 0;
            return bi.compareTo(ai); // PRIMARY FIRST
          });

          raw['images'] = imgs; // replace sorted images
        }

        setState(() {
          carData = raw;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // UPDATED
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "Sell Timing",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : carData == null
          ? const Center(
              child: Text(
                "No car details found",
                style: TextStyle(color: Colors.black54),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMediaCarousel(),
                  const SizedBox(height: 10),
                  _buildPageIndicators(),
                  const SizedBox(height: 24),

                  // Car Title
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

                  const Text(
                    "When do you want to sell your car?",
                    style: TextStyle(
                      color: Color(0xFF5A4632),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 15),

                  ...options.map((option) {
                    final isSelected = selectedOption == option;
                    return GestureDetector(
                      onTap: () {
                        setState(() => selectedOption = option);
                        Future.delayed(const Duration(milliseconds: 300), () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  CarPriceResultScreen(carId: widget.carId),
                            ),
                          );
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppTheme.primaryColor
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 5,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            option,
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.black
                                  : const Color(0xFF5A4632),
                              fontSize: 16,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }

  // ---------------- Media Carousel ----------------
  Widget _buildMediaCarousel() {
    final images = carData?['images'] ?? [];

    if (images.isEmpty) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFF5A4632).withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.black45,
            size: 50,
          ),
        ),
      );
    }

    return SizedBox(
      height: 240,
      child: PageView.builder(
        controller: _pageController,
        itemCount: images.length,
        onPageChanged: (index) => setState(() => _currentPage = index),
        itemBuilder: (context, index) {
          final imgUrl =
              "https://mobileapp.moryacars.in/storage/${images[index]['image_path']}";

          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              imgUrl,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          );
        },
      ),
    );
  }

  // ---------------- Page Indicators ----------------
  Widget _buildPageIndicators() {
    final images = carData?['images'] ?? [];
    if (images.length <= 1) return const SizedBox.shrink();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        images.length,
        (index) => AnimatedContainer(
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
        ),
      ),
    );
  }

  // ---------------- Overview Grid ----------------
  Widget _buildOverviewGrid() {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildInfoCard(
          Icons.speed_outlined,
          "KM Driven",
          carData!['km_driven']?.toString() ?? '--',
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
          carData!['year']?.toString() ?? '--',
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
        _buildInfoCard(
          Icons.currency_rupee_outlined,
          "Price",
          carData!['price']?.toString() ?? '--',
        ),
      ],
    );
  }

  Widget _buildInfoCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white, // UPDATED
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
          Icon(icon, color: AppTheme.primaryColor, size: 26),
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
//fetchCarDetails()