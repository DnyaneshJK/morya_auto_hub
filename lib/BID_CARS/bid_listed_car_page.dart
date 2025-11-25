import 'package:flutter/material.dart';
import 'package:morya_cars/BID_CARS/bid_now.dart';
import 'dart:io';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';

// --- Car details model (Unchanged) ---
class CarDetails {
  final String brand;
  final String carNumber;
  final String model;
  final String year;
  final String transmission;
  final String fuelType;
  final String kmDriven;
  final String logoPath;
  final List<String> filePaths;
  final String sellTiming;
  final String? insuranceInfo;
  final String? ownershipInfo;
  final String? accidentHistory;
  final String? location;
  String price;

  CarDetails({
    required this.brand,
    required this.carNumber,
    required this.model,
    required this.year,
    required this.transmission,
    required this.fuelType,
    required this.kmDriven,
    required this.logoPath,
    required this.filePaths,
    required this.sellTiming,
    this.insuranceInfo,
    this.ownershipInfo,
    this.accidentHistory,
    this.location,
    required this.price,
  });
}

// --- Static list for temporary storage ---
class CarStorage {
  static List<CarDetails> carListings = [];
}

// --- Main Page ---
class BidListedCarPage extends StatefulWidget {
  final CarDetails? newCarListing;

  const BidListedCarPage({super.key, this.newCarListing});

  @override
  State<BidListedCarPage> createState() => _BidListedCarPageState();
}

class _BidListedCarPageState extends State<BidListedCarPage> {
  String searchQuery = '';
  bool sortLowestFirst = false;
  int selectedIndex = 1;

  @override
  void initState() {
    super.initState();
    if (widget.newCarListing != null &&
        !CarStorage.carListings.contains(widget.newCarListing)) {
      CarStorage.carListings.insert(0, widget.newCarListing!);
    }
  }

  List<CarDetails> get filteredCars {
    List<CarDetails> filtered = CarStorage.carListings
        .where(
          (car) =>
              car.brand.toLowerCase().contains(searchQuery.toLowerCase()) ||
              car.model.toLowerCase().contains(searchQuery.toLowerCase()),
        )
        .toList();

    if (sortLowestFirst) {
      filtered.sort(
        (a, b) => _extractPrice(a.price).compareTo(_extractPrice(b.price)),
      );
    }

    return filtered;
  }

  double _extractPrice(String price) {
    final cleaned = price.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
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

  void _navigateToCarDetails(CarDetails car) async {
    final int carIndex = CarStorage.carListings.indexOf(car);

    final newPriceValue = await Navigator.push<double>(
      context,
      MaterialPageRoute(
        builder: (_) => BidNowPage(
          brand: car.brand,
          model: car.model,
          carNumber: car.carNumber,
          year: car.year,
          transmission: car.transmission,
          fuelType: car.fuelType,
          kmDriven: car.kmDriven,
          logoPath: car.logoPath,
          filePaths: car.filePaths,
          price: car.price,
          location: car.location,
          ownershipInfo: car.ownershipInfo,
          insuranceInfo: car.insuranceInfo,
          accidentHistory: car.accidentHistory,
        ),
      ),
    );

    if (newPriceValue != null) {
      setState(() {
        CarStorage.carListings[carIndex].price =
            "${newPriceValue.toStringAsFixed(2)} ";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // THEME UPDATED
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "LIVE AUCTION CARS",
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

      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
        child: Column(
          children: [
            // SEARCH BAR
            TextField(
              onChanged: (value) => setState(() => searchQuery = value),
              style: const TextStyle(color: Colors.black),
              decoration: InputDecoration(
                hintText: "Search Cars...",
                hintStyle: const TextStyle(color: Colors.black54),
                prefixIcon: const Icon(Icons.search, color: Colors.black87),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // FILTER + SORT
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
                    onPressed: () =>
                        setState(() => sortLowestFirst = !sortLowestFirst),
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
                        "No cars found.",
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
                            onCarTapped: _navigateToCarDetails,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),

      // BOTTOM NAV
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
              icon: Icons.gavel,
              label: "Bid",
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

// --- CAR CARD ---
class _CarCard extends StatefulWidget {
  final CarDetails car;
  final Function(CarDetails) onCarTapped;

  const _CarCard({required this.car, required this.onCarTapped});

  @override
  State<_CarCard> createState() => _CarCardState();
}

class _CarCardState extends State<_CarCard> {
  int _currentImage = 0;

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    final images = car.filePaths.isNotEmpty
        ? car.filePaths
        : ['assets/logo.jpg'];

    return GestureDetector(
      onTap: () => widget.onCarTapped(car),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white, // CARD UPDATED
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
                      itemCount: images.length,
                      onPageChanged: (index) =>
                          setState(() => _currentImage = index),
                      itemBuilder: (context, index) {
                        final image = images[index];
                        final ImageProvider provider =
                            image.startsWith('assets/')
                            ? AssetImage(image)
                            : FileImage(File(image)) as ImageProvider;

                        return Image(image: provider, fit: BoxFit.cover);
                      },
                    ),
                  ),
                ),

                Positioned(
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      images.length,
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

            // DETAILS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${car.year} ${car.brand} ${car.model}",
                    style: const TextStyle(
                      color: Color(0xFF5A4632),
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _specChip("${car.kmDriven}"),
                      _specChip(car.fuelType),
                      _specChip(car.transmission),
                      _specChip(car.carNumber),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "₹${car.price}",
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
                  const SizedBox(height: 12),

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
                          car.location ?? "Unknown Location",
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => widget.onCarTapped(car),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: const Text(
                        "BID NOW",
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
        color: Colors.black12,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.black87, fontSize: 12),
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
