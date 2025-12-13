import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';
import 'bid_now.dart';

class BidListedCarPage extends StatefulWidget {
  const BidListedCarPage({super.key});

  @override
  State<BidListedCarPage> createState() => _BidListedCarPageState();
}

class _BidListedCarPageState extends State<BidListedCarPage> {
  static const Color pageBg = Color(0xFFEDE8D0);
  static const String _baseUrl = "https://mobileapp.moryacars.in/api/v1";

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';

  final List<dynamic> _auctions = [];
  bool isLoading = true;
  bool popupShown = false;
  bool _isFetching = false;

  final Map<int, String> primaryImageCache = {};
  int selectedIndex = 2;

  @override
  void initState() {
    super.initState();
    _fetchAuctions();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    primaryImageCache.clear();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() => _searchQuery = _searchController.text.trim());
    });
  }

  Future<void> _fetchAuctions() async {
    if (_isFetching) return;
    _isFetching = true;

    setState(() => isLoading = true);

    final uri = Uri.parse('$_baseUrl/auctions');

    try {
      final response = await http
          .get(uri, headers: {"Accept": "application/json"})
          .timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final List auctions = decoded["data"] ?? [];

        // FILTER APPROVED + SCHEDULED CARS ONLY
        _auctions
          ..clear()
          ..addAll(
            auctions.where((item) {
              final car = item["car_listing"];
              if (car == null) return false;

              final listingStatus = (car["status"] ?? "")
                  .toString()
                  .toLowerCase();
              final auctionStatus = (car["auction_status"] ?? "")
                  .toString()
                  .toLowerCase();

              return listingStatus == "approved" &&
                  (auctionStatus == "scheduled" || auctionStatus == "approved");
            }),
          );

        // 1. scheduled → latest updated_at first
        // 2. approved
        // 3. everything else

        int priority(String status) {
          if (status == "scheduled") return 0; // highest
          if (status == "approved") return 1; // medium
          return 2; // lowest
        }

        _auctions.sort((a, b) {
          final carA = a["car_listing"];
          final carB = b["car_listing"];

          String aStatus = (carA["auction_status"] ?? "").toLowerCase();
          String bStatus = (carB["auction_status"] ?? "").toLowerCase();

          // Compare by priority first
          int pA = priority(aStatus);
          int pB = priority(bStatus);

          if (pA != pB) {
            return pA.compareTo(pB); // lower number = higher priority
          }

          // If both have same priority and are "scheduled",
          // show latest updated_at first (descending sort)
          if (aStatus == "scheduled") {
            DateTime aTime =
                DateTime.tryParse(carA["updated_at"] ?? "") ?? DateTime(2000);
            DateTime bTime =
                DateTime.tryParse(carB["updated_at"] ?? "") ?? DateTime(2000);

            return bTime.compareTo(aTime); // latest first
          }

          return 0;
        });
      }
    } catch (e) {
      debugPrint("Error fetching auctions: $e");
    }

    isLoading = false;
    _isFetching = false;
    if (mounted) setState(() {});
  }

  List<Map<String, dynamic>> get _filteredAuctions {
    List<Map<String, dynamic>> list = _auctions
        .map<Map<String, dynamic>>((item) => Map<String, dynamic>.from(item))
        .toList();

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((item) {
        final car = item["car_listing"];
        if (car == null) return false;

        final make = (car["make"] ?? "").toString().toLowerCase();
        final model = (car["model"] ?? "").toString().toLowerCase();
        return make.contains(q) || model.contains(q);
      }).toList();
    }

    return list;
  }

  void onNavTap(int index) {
    setState(() => selectedIndex = index);
    if (index == 0) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredAuctions;

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: pageBg,
        elevation: 0,
        title: const Text(
          "LISTED CARS FOR BIDDING",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: "Search Cars...",
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  Expanded(
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final auctionItem = list[index];

                        final int auctionId = auctionItem["id"];
                        final car = auctionItem["car_listing"];
                        final int carListingId = car["id"];

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _CarCard(
                            car: car,
                            parentState: this,
                            onCarTapped: (_) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      BidNowPage(auctionId: auctionId),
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
      bottomNavigationBar: buildBottomNav(),
    );
  }

  Widget buildBottomNav() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: pageBg,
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
            icon: Icons.gavel,
            label: "Bid",
            isActive: selectedIndex == 2,
            onTap: () => onNavTap(2),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// CAR CARD - production-ready image loading + caching
// Uses GET /car-listings/{id} to fetch images and caches them in-memory
// ---------------------------------------------------------------------
class _CarCard extends StatefulWidget {
  final Map<String, dynamic> car;
  final Function(dynamic) onCarTapped;
  final _BidListedCarPageState parentState;

  const _CarCard({
    required this.car,
    required this.onCarTapped,
    required this.parentState,
    super.key,
  });

  @override
  State<_CarCard> createState() => _CarCardState();
}

class _CarCardState extends State<_CarCard> {
  bool loadingImage = true;
  String? primaryImage;
  Map<String, dynamic>? enrichedCar;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final parent = widget.parentState;

    // car_listing.id (ALWAYS AVAILABLE)
    final int? carId = widget.car["id"];

    if (carId != null && parent.primaryImageCache.containsKey(carId)) {
      primaryImage = parent.primaryImageCache[carId];
      loadingImage = false;
      if (mounted) setState(() {});
      return;
    }

    if (carId != null) {
      final url = Uri.parse(
        "https://mobileapp.moryacars.in/api/v1/car-listings/$carId",
      );

      try {
        final res = await http
            .get(url, headers: {"Accept": "application/json"})
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          enrichedCar = decoded["data"];

          final images = enrichedCar?["images"] as List<dynamic>?;

          if (images != null && images.isNotEmpty) {
            final path = images.first["image_path"]?.toString();
            if (path != null && path.isNotEmpty) {
              primaryImage = "https://mobileapp.moryacars.in/storage/$path";
            }
          }
        }
      } catch (e) {
        debugPrint("Image load error for Car ID $carId → $e");
      }

      parent.primaryImageCache[carId] = primaryImage ?? "";
    }

    // Fallback if backend returns no images
    if (primaryImage == null || primaryImage!.isEmpty) {
      final altPath =
          widget.car["image_path"] ??
          widget.car["image"] ??
          widget.car["thumbnail"];

      if (altPath != null && altPath.toString().isNotEmpty) {
        final p = altPath.toString();
        primaryImage = p.startsWith("http")
            ? p
            : "https://mobileapp.moryacars.in/storage/$p";
      }
    }

    loadingImage = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.car;

    String price = (enrichedCar?['price'] ?? car['price'] ?? '0').toString();
    if (price.contains(".")) price = price.split(".").first;

    final title =
        "${car['year'] ?? ''} ${car['make'] ?? ''} ${car['model'] ?? ''}";

    final km = car["km_driven"] ?? enrichedCar?["km_driven"];
    final fuel = car["fuel_type"] ?? enrichedCar?["fuel_type"];
    final trans = car["transmission"] ?? enrichedCar?["transmission"];
    final city = car["location_city"] ?? enrichedCar?["location_city"];

    return GestureDetector(
      onTap: () => widget.onCarTapped(car),
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // IMAGE SECTION
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: SizedBox(
                height: 190,
                width: double.infinity,
                child: loadingImage
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.amber),
                      )
                    : (primaryImage != null && primaryImage!.isNotEmpty)
                    ? Image.network(
                        primaryImage!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _fallbackMessage(),
                      )
                    : _fallbackMessage(),
              ),
            ),

            // DETAILS
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (km != null) _chip("$km km"),
                      if (fuel != null) _chip("$fuel"),
                      if (trans != null) _chip("$trans"),
                      if (city != null) _chip("$city"),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Text(
                    "Current Bid: ₹$price",
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Color.fromARGB(255, 252, 158, 19),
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

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
    );
  }

  Widget _fallbackMessage() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          "Image not available",
          style: TextStyle(
            color: Colors.black.withOpacity(0.4),
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------
// BOTTOM NAV ITEM
// ----------------------------------------------------------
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
    super.key,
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
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: isActive ? AppTheme.primaryColor : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
