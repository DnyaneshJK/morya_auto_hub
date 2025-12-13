import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/theme/app_theme.dart';

class BookingCarViewPage extends StatefulWidget {
  final int carId;

  const BookingCarViewPage({super.key, required this.carId});

  @override
  State<BookingCarViewPage> createState() => _BookingCarViewPageState();
}

class _BookingCarViewPageState extends State<BookingCarViewPage> {
  Map<String, dynamic>? carData;
  bool isLoading = true;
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

  // -------------------------------------------------------------------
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
          "Car Details",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.brown))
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

                      Text(
                        "${carData!['make'] ?? ''} ${carData!['model'] ?? '--'}",
                        style: const TextStyle(
                          color: Color(0xFF5A4632),
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        "₹ ${formatPrice(carData!['price'])}",
                        style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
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

                      const SizedBox(height: 15),

                      _buildOverviewGrid(),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
    );
  }

  // -------------------------------------------------------------------
  String formatPrice(dynamic value) {
    if (value == null) return "--";
    double price = double.tryParse(value.toString()) ?? 0;

    if (price >= 10000000) {
      double crore = price / 10000000;
      return crore == crore.roundToDouble()
          ? "${crore.toInt()} Crore"
          : "${crore.toStringAsFixed(1)} Crore";
    }

    if (price >= 100000) {
      double lakh = price / 100000;
      return lakh == lakh.roundToDouble()
          ? "${lakh.toInt()} Lakh"
          : "${lakh.toStringAsFixed(1)} Lakh";
    }

    if (price >= 1000) {
      double thousand = price / 1000;
      return thousand == thousand.roundToDouble()
          ? "${thousand.toInt()} Thousand"
          : "${thousand.toStringAsFixed(1)} Thousand";
    }

    return price.toInt().toString();
  }

  // --------------------- UI BELOW THIS IS UNCHANGED ---------------------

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
        ],
      ),
    );
  }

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

  Widget _buildOverviewGrid() {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildInfoCard(Icons.speed_outlined, "KM Driven",
            carData!['km_driven'].toString()),
        _buildInfoCard(Icons.local_gas_station_outlined, "Fuel",
            carData!['fuel_type']),
        _buildInfoCard(Icons.settings_outlined, "Transmission",
            carData!['transmission']),
        _buildInfoCard(Icons.calendar_today_outlined, "Year",
            carData!['year'].toString()),
        _buildInfoCard(
            Icons.color_lens_outlined, "Color", carData!['color']),
        _buildInfoCard(Icons.person_outline, "Owner",
            carData!['owner_count'].toString()),
        _buildInfoCard(Icons.location_on_outlined, "City",
            carData!['registration_city']),
        _buildInfoCard(Icons.badge_outlined, "Reg. No",
            carData!['registration_number']),
      ],
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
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
          Icon(icon, color: AppTheme.primaryColor, size: 28),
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
}
