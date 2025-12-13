import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/SELL_CARS/filters_page.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/dashboard_screen.dart';
import 'book_now.dart';
import 'package:intl/intl.dart';

class SellListedCarPage extends StatefulWidget {
  const SellListedCarPage({super.key});

  @override
  State<SellListedCarPage> createState() => _SellListedCarPageState();
}

class _SellListedCarPageState extends State<SellListedCarPage> {
  String searchQuery = '';
  Map<String, dynamic>? appliedFilters;
  String? appliedSort;
  int selectedIndex = 1;

  bool isLoading = true;
  bool isLoadingMore = false;
  bool hasMore = true;
  bool popupShown = false;

  int currentPage = 1;
  List<dynamic> cars = [];
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  ScrollController scrollController = ScrollController();
  Map<int, String> primaryImageCache = {};

  static _SellListedCarPageState of(BuildContext context) =>
      context.findAncestorStateOfType<_SellListedCarPageState>()!;

  @override
  void initState() {
    super.initState();
    fetchCars(page: 1, reset: true);

    scrollController.addListener(() {
      if (scrollController.position.pixels >=
          scrollController.position.maxScrollExtent - 150) {
        loadMoreCars();
      }
    });
  }

  @override
  void dispose() {
    primaryImageCache.clear();
    scrollController.dispose();
    super.dispose();
  }

  bool isApproved(dynamic car) {
    final status1 = car["status"]?.toString().toLowerCase();
    final status2 = car["car_detail"]?["status"]?.toString().toLowerCase();
    return status1 == "approved" || status2 == "approved";
  }

  Future<void> fetchCars({int page = 1, bool reset = false}) async {
    try {
      if (reset) {
        setState(() {
          cars.clear();
          isLoading = true;
          hasMore = true;
        });
      }

      final query = {
        "page": page.toString(),
        if (appliedFilters?["make"] != null) "make": appliedFilters!["make"],
        if (appliedFilters?["model"] != null) "model": appliedFilters!["model"],
        if (appliedFilters?["year"] != null) "year": appliedFilters!["year"],
        if (appliedFilters?["km"] != null)
          "km": appliedFilters!["km"].toString(),
        if (appliedFilters?["fuel_type"] != null)
          "fuel_type": appliedFilters!["fuel_type"],
        if (appliedFilters?["transmission"] != null)
          "transmission": appliedFilters!["transmission"],
        if (appliedFilters?["body_type"] != null)
          "body_type": appliedFilters!["body_type"],
        if (appliedFilters?["owner_count"] != null)
          "owner_count": appliedFilters!["owner_count"].toString(),
        if (appliedFilters?["city"] != null) "city": appliedFilters!["city"],
        if (appliedSort != null) "sort": appliedSort!,
      };

      final String endpoint =
          (appliedFilters != null && appliedFilters!.isNotEmpty) ||
              appliedSort != null
          ? "$baseUrl/filters/car-listings"
          : "$baseUrl/car-listings";

      final uri = Uri.parse(endpoint).replace(queryParameters: query);

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list;
        int pageSize;

        // If filters applied → use decoded["cars"]
        if ((appliedFilters != null && appliedFilters!.isNotEmpty) ||
            appliedSort != null) {
          list = decoded['cars']['data'] ?? [];
          pageSize = decoded['cars']['per_page'] ?? 20;
        }
        // Normal mode → use decoded["data"]
        else {
          list = decoded['data']['data'] ?? [];
          pageSize = decoded['data']['per_page'] ?? 20;
        }

        List<dynamic> approvedCars = list
            .where((car) => isApproved(car))
            .toList();

        setState(() {
          if (reset) {
            cars = approvedCars;
          } else {
            cars.addAll(approvedCars);
          }
          isLoading = false;
        });

        hasMore = list.length == pageSize;

        if (cars.length >= 30 && !popupShown) {
          popupShown = true;
          Future.delayed(const Duration(milliseconds: 500), () => showPopup());
        }
      }
    } catch (e) {}
  }

  Future<void> loadMoreCars() async {
    if (!mounted) return;
    if (isLoadingMore || !hasMore) return;

    setState(() => isLoadingMore = true);

    final nextPage = currentPage + 1;
    await fetchCars(page: nextPage);

    if (!mounted) return;

    setState(() {
      currentPage = nextPage;
      isLoadingMore = false;
    });
  }

  String formatIndianPrice(dynamic value) {
    if (value == null) return "--";

    double amount = double.tryParse(value.toString()) ?? 0;

    String clean(String v) => v.endsWith(".0") ? v.replaceAll(".0", "") : v;

    if (amount >= 10000000) {
      String cr = (amount / 10000000).toStringAsFixed(1);
      return "${clean(cr)} Cr";
    } else if (amount >= 100000) {
      String lakh = (amount / 100000).toStringAsFixed(1);
      return "${clean(lakh)} Lakh";
    } else if (amount >= 1000) {
      final formatter = NumberFormat.decimalPattern('en_IN');
      return formatter.format(amount.toInt());
    } else {
      return amount.toInt().toString();
    }
  }

  void showPopup() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Not finding your car?"),
        content: const Text("Try searching by brand or model."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
              );
            },
            child: const Text("Go to Search"),
          ),
        ],
      ),
    );
  }

  List<dynamic> get filteredCars {
    return cars.where((car) {
      final brand = (car['make'] ?? '').toLowerCase();
      final model = (car['model'] ?? '').toLowerCase();
      return brand.contains(searchQuery.toLowerCase()) ||
          model.contains(searchQuery.toLowerCase());
    }).toList();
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
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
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
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  TextField(
                    onChanged: (v) => setState(() => searchQuery = v),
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const FiltersPage(),
                              ),
                            );

                            if (result != null) {
                              appliedFilters = result;
                              currentPage = 1;
                              await fetchCars(page: 1, reset: true);
                            }
                          },
                          icon: const Icon(Icons.filter_list),
                          label: const Text("Filters"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final choice = await showDialog<String>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text("Sort Cars"),
                                content: const Text(
                                  "Select sorting method below:",
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, "low"),
                                    child: const Text("Low → High"),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, "high"),
                                    child: const Text("High → Low"),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, "cancel"),
                                    child: const Text("Cancel"),
                                  ),
                                ],
                              ),
                            );

                            if (choice == "low") {
                              appliedSort = "low_to_high";
                              currentPage = 1;
                              await fetchCars(page: 1, reset: true);
                            } else if (choice == "high") {
                              appliedSort = "high_to_low";
                              currentPage = 1;
                              await fetchCars(page: 1, reset: true);
                            }
                          },
                          icon: const Icon(Icons.swap_vert),
                          label: const Text(
                            "Sort",
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: filteredCars.isEmpty
                        ? const Center(
                            child: Text(
                              "No cars available",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.black54,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: filteredCars.length + 1,
                            itemBuilder: (context, index) {
                              if (index == filteredCars.length) {
                                return hasMore
                                    ? const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(20),
                                          child: CircularProgressIndicator(),
                                        ),
                                      )
                                    : const SizedBox();
                              }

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
      bottomNavigationBar: buildBottomNav(),
    );
  }

  Widget buildBottomNav() {
    return Container(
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
    );
  }
}

class _CarCard extends StatefulWidget {
  final dynamic car;
  final Function(dynamic) onCarTapped;

  const _CarCard({required this.car, required this.onCarTapped});

  @override
  State<_CarCard> createState() => _CarCardState();
}

class _CarCardState extends State<_CarCard> {
  bool loadingImage = true;
  String? primaryImage;

  @override
  void initState() {
    super.initState();
    loadImage();
  }

  Future<void> loadImage() async {
    final parent = _SellListedCarPageState.of(context);
    final int carId = widget.car["id"];

    if (parent.primaryImageCache.containsKey(carId)) {
      primaryImage = parent.primaryImageCache[carId];
      loadingImage = false;
      setState(() {});
      return;
    }

    try {
      final res = await http.get(
        Uri.parse("https://mobileapp.moryacars.in/api/v1/car-listings/$carId"),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final imgs = data["data"]["images"];

        if (imgs != null && imgs.isNotEmpty) {
          primaryImage =
              "https://mobileapp.moryacars.in/storage/${imgs[0]["image_path"]}";
        }
      }
    } catch (_) {}

    parent.primaryImageCache[carId] = primaryImage ?? "";
    loadingImage = false;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.car;
    dynamic price = car['price'];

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
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${car['year']} ${car['make']} ${car['model']}",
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
                      if (car['km_driven'] != null)
                        _featureChip("${car['km_driven']} km"),
                      if (car['fuel_type'] != null)
                        _featureChip("${car['fuel_type']}"),
                      if (car['transmission'] != null)
                        _featureChip("${car['transmission']}"),
                      if (car["location_city"] != null &&
                          car["location_city"].toString().trim().isNotEmpty)
                        _featureChip("${car["location_city"]}"),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    "₹${_SellListedCarPageState.of(context).formatIndianPrice(price)}",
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

  Widget _featureChip(String text) {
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
