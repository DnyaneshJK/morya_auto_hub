import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';

class BookNowPage extends StatefulWidget {
  final int carId;

  const BookNowPage({super.key, required this.carId});

  @override
  State<BookNowPage> createState() => _BookNowPageState();
}

class _BookNowPageState extends State<BookNowPage> {
  Map<String, dynamic>? carData;
  bool isLoading = true;
  bool isFavorite = false;
  int _currentPage = 0;
  final PageController _pageController = PageController();

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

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
        final json = jsonDecode(response.body);
        setState(() {
          carData = json['data'];
          isLoading = false;
        });
      } else {
        print("Failed to fetch car details: ${response.statusCode}");
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error fetching car details: $e");
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // NEW BACKGROUND
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF5A4632)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Car Details",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: AppTheme.primaryColor,
            ),
            onPressed: () => setState(() => isFavorite = !isFavorite),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Color(0xFF5A4632)),
            onPressed: () {
              if (carData != null) {
                Share.share(
                  "Check out this ${carData!['make']} ${carData!['model']} listed for ₹${carData!['price']} on Morya Cars!",
                );
              }
            },
          ),
        ],
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : carData == null
          ? const Center(
              child: Text(
                "Car details not found.",
                style: TextStyle(color: Colors.black54),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMediaCarousel(),
                  const SizedBox(height: 10),
                  _buildPageIndicators(),
                  const SizedBox(height: 20),

                  // CAR TITLE
                  Text(
                    "${carData!['make'] ?? ''} ${carData!['model'] ?? ''}",
                    style: const TextStyle(
                      color: Color(0xFF5A4632),
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),

                  // PRICE
                  Text(
                    "₹ ${carData!['price'] ?? '--'}",
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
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

                  Center(
                    child: Text(
                      "₹ ${carData!['price'] ?? '--'}",
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),

                  _buildButton("BOOK NOW", AppTheme.primaryColor, Colors.black),
                ],
              ),
            ),
    );
  }

  // 🖼 MEDIA CAROUSEL
  Widget _buildMediaCarousel() {
    final images = carData?['images'] ?? [];

    if (images.isEmpty) {
      return Container(
        height: 230,
        decoration: BoxDecoration(
          color: const Color(0xFF5A4632).withOpacity(0.1),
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

    return Container(
      height: 250,
      decoration: BoxDecoration(
        color: const Color(0xFF5A4632).withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: images.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) {
              final url =
                  "https://mobileapp.moryacars.in/storage/${images[index]['image_path']}";

              return ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              );
            },
          ),

          // arrows
          if (images.length > 1)
            _carouselArrow(
              Icons.arrow_back_ios,
              Alignment.centerLeft,
              () => _pageController.previousPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeIn,
              ),
            ),
          if (images.length > 1)
            _carouselArrow(
              Icons.arrow_forward_ios,
              Alignment.centerRight,
              () => _pageController.nextPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeIn,
              ),
            ),
        ],
      ),
    );
  }

  Widget _carouselArrow(
    IconData icon,
    Alignment alignment,
    VoidCallback onTap,
  ) {
    return Align(
      alignment: alignment,
      child: IconButton(
        icon: Icon(icon, color: Colors.black87),
        onPressed: onTap,
      ),
    );
  }

  // ●●● INDICATORS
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

  // 🧾 OVERVIEW GRID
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
          "Fuel",
          carData!['fuel_type'] ?? '--',
        ),
        _buildInfoCard(
          Icons.settings_outlined,
          "Transmission",
          carData!['transmission'] ?? '--',
        ),
        _buildInfoCard(
          Icons.calendar_today_outlined,
          "Year",
          carData!['year']?.toString() ?? '--',
        ),
        _buildInfoCard(
          Icons.color_lens_outlined,
          "Color",
          carData!['color'] ?? '--',
        ),
        _buildInfoCard(
          Icons.person_outline,
          "Owner",
          carData!['owner_count']?.toString() ?? '--',
        ),
        _buildInfoCard(
          Icons.location_on_outlined,
          "City",
          carData!['registration_city'] ?? '--',
        ),
        _buildInfoCard(
          Icons.badge_outlined,
          "Reg. No",
          carData!['registration_number'] ?? '--',
        ),
      ],
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white, // White card
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: AppTheme.primaryColor, // Gold/Yellow accent
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              color: Colors.black87,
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
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // 🟢 BOOK NOW BUTTON
  Widget _buildButton(String text, Color bg, Color fg) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () {},
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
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
}
