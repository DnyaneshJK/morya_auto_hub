import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';
import 'book_now.dart';

class SellListedCarPage extends StatefulWidget {
  const SellListedCarPage({super.key});

  @override
  State<SellListedCarPage> createState() => _SellListedCarPageState();
}

class _SellListedCarPageState extends State<SellListedCarPage> {
  String searchQuery = '';
  bool sortLowestFirst = false;
  int selectedIndex = 1;
  bool isLoading = true;
  List<dynamic> cars = [];

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  @override
  void initState() {
    super.initState();
    fetchAllCars();
  }

  Future<void> fetchAllCars() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/car-listings'),
        headers: {"Accept": "application/json"},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        List<dynamic> list = [];

        if (data['data'] is List) {
          list = data['data'];
        } else if (data['data'] is Map && data['data']['data'] is List) {
          list = data['data']['data'];
        }

        setState(() {
          cars = list.where((car) => car["status"] == "approved").toList();
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error fetching cars: $e");
      setState(() => isLoading = false);
    }
  }

  List<dynamic> get filteredCars {
    List<dynamic> filtered = cars.where((car) {
      final brand = (car['make'] ?? '').toString().toLowerCase();
      final model = (car['model'] ?? '').toString().toLowerCase();
      return brand.contains(searchQuery.toLowerCase()) ||
          model.contains(searchQuery.toLowerCase());
    }).toList();

    if (sortLowestFirst) {
      filtered.sort((a, b) {
        final aPrice = double.tryParse(a['price'].toString()) ?? 0;
        final bPrice = double.tryParse(b['price'].toString()) ?? 0;
        return aPrice.compareTo(bPrice);
      });
    }
    return filtered;
  }

  void onNavTap(int index) {
    setState(() => selectedIndex = index);
    if (index == 0) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // UPDATED THEME
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "INSTANT BUY OFFER",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.notifications_none_rounded,
              color: AppTheme.primaryColor,
              size: 28,
            ),
            onPressed: () {},
          ),
        ],
      ),

      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 4,
              ),
              child: Column(
                children: [
                  // SEARCH BAR
                  TextField(
                    onChanged: (value) => setState(() => searchQuery = value),
                    style: const TextStyle(color: Colors.black),
                    decoration: InputDecoration(
                      hintText: "Search Cars...",
                      hintStyle: const TextStyle(color: Colors.black54),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.black87,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // FILTERS + SORT
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {},
                          icon: const Icon(
                            Icons.filter_list,
                            color: Color(0xFF5A4632),
                          ),
                          label: const Text(
                            "Filters",
                            style: TextStyle(color: Color(0xFF5A4632)),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => setState(
                            () => sortLowestFirst = !sortLowestFirst,
                          ),
                          icon: Icon(
                            Icons.swap_vert,
                            color: sortLowestFirst
                                ? Colors.black
                                : const Color(0xFF5A4632),
                          ),
                          label: Text(
                            sortLowestFirst ? "Lowest ↑" : "Sort",
                            style: TextStyle(
                              color: sortLowestFirst
                                  ? Colors.black
                                  : const Color(0xFF5A4632),
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: sortLowestFirst
                                ? AppTheme.primaryColor
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // CAR LIST
                  Expanded(
                    child: filteredCars.isEmpty
                        ? const Center(
                            child: Text(
                              "No cars available.",
                              style: TextStyle(
                                color: Color(0xFF5A4632),
                                fontSize: 16,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filteredCars.length,
                            itemBuilder: (context, index) {
                              final car = filteredCars[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _CarCard(
                                  car: car,
                                  onCarTapped: (_) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            BookNowPage(carId: car['id']),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),

      // BOTTOM NAV BAR
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        color: const Color(0xFFEDE8D0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _BottomNavItem(
              icon: Icons.home,
              label: "Home",
              isActive: selectedIndex == 0,
              onTap: () => onNavTap(0),
            ),
            _BottomNavItem(
              icon: Icons.sell,
              label: "Sell",
              isActive: selectedIndex == 1,
              onTap: () => onNavTap(1),
            ),
            _BottomNavItem(
              icon: Icons.favorite,
              label: "Favorite",
              isActive: selectedIndex == 2,
              onTap: () => onNavTap(2),
            ),
          ],
        ),
      ),
    );
  }
}

// --- CAR CARD (THEME UPDATED ONLY) ---
class _CarCard extends StatefulWidget {
  final dynamic car;
  final Function(dynamic) onCarTapped;

  const _CarCard({required this.car, required this.onCarTapped});

  @override
  State<_CarCard> createState() => _CarCardState();
}

class _CarCardState extends State<_CarCard> {
  int _currentImage = 0;

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    final images = (car['images'] ?? []) as List;

    final List<String> imageUrls = images.isNotEmpty
        ? images
              .map(
                (img) =>
                    "https://mobileapp.moryacars.in/storage/${img['image_path']}",
              )
              .toList()
        : ['https://mobileapp.moryacars.in/assets/logo.png'];

    return GestureDetector(
      onTap: () => widget.onCarTapped(car),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // IMAGE CAROUSEL
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  child: SizedBox(
                    height: 190,
                    width: double.infinity,
                    child: PageView.builder(
                      itemCount: imageUrls.length,
                      onPageChanged: (index) =>
                          setState(() => _currentImage = index),
                      itemBuilder: (context, index) {
                        return Image.network(
                          imageUrls[index],
                          fit: BoxFit.cover,
                          errorBuilder: (context, e, s) => Container(
                            color: Colors.black,
                            child: const Icon(
                              Icons.directions_car,
                              color: Colors.white70,
                              size: 40,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // PAGE INDICATOR
                Positioned(
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      imageUrls.length,
                      (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: _currentImage == index ? 8 : 6,
                        height: _currentImage == index ? 8 : 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _currentImage == index
                              ? AppTheme.primaryColor
                              : Colors.black26,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // CAR INFO
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${car['year'] ?? ''} ${car['make'] ?? ''} ${car['model'] ?? ''}",
                    style: const TextStyle(
                      color: Color(0xFF5A4632),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _specChip("${car['km_driven'] ?? '--'} km"),
                      _specChip("${car['fuel_type'] ?? 'N/A'}"),
                      _specChip("${car['transmission'] ?? 'N/A'}"),
                      _specChip("${car['registration_number'] ?? 'N/A'}"),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "₹${car['price'] ?? '--'}",
                        style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        "+ other charges",
                        style: TextStyle(color: Colors.black54, fontSize: 11),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Colors.black54,
                        size: 16,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          car['registration_city'] ?? "Unknown Location",
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => widget.onCarTapped(car),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        "BUY NOW",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          letterSpacing: 0.5,
                        ),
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
  }

  Widget _specChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF5A4632).withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Color(0xFF5A4632), fontSize: 12),
      ),
    );
  }
}

// --- Bottom Navigation ---
class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isActive ? AppTheme.primaryColor : Colors.black54,
            size: 26,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isActive ? AppTheme.primaryColor : Colors.black54,
              fontSize: 12,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
