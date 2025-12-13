import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class CitySelectionPage extends StatefulWidget {
  const CitySelectionPage({super.key});

  @override
  State<CitySelectionPage> createState() => _CitySelectionPageState();
}

class _CitySelectionPageState extends State<CitySelectionPage> {
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";
  final TextEditingController _searchController = TextEditingController();

  List<String> cities = [];
  String? topResult; // ← NEW (popular icon OR simple text result)

  int currentPage = 1;
  bool isLoading = false;
  bool isSearching = false;
  bool hasMore = true;

  final List<Map<String, String>> popularCities = [
    {'name': 'Mumbai', 'asset': 'assets/city_icons/mumbai.png'},
    {'name': 'Delhi NCR', 'asset': 'assets/city_icons/delhi.png'},
    {'name': 'Bengaluru', 'asset': 'assets/city_icons/bengaluru.png'},
    {'name': 'Hyderabad', 'asset': 'assets/city_icons/hyderabad.png'},
    {'name': 'Chandigarh', 'asset': 'assets/city_icons/chandigarh.png'},
    {'name': 'Ahmedabad', 'asset': 'assets/city_icons/ahmedabad.png'},
    {'name': 'Pune', 'asset': 'assets/city_icons/pune.png'},
    {'name': 'Chennai', 'asset': 'assets/city_icons/chennai.png'},
    {'name': 'Kolkata', 'asset': 'assets/city_icons/kolkata.png'},
    {'name': 'Kochi', 'asset': 'assets/city_icons/kochi.png'},
  ];

  @override
  void initState() {
    super.initState();
    loadPaginatedCities();
  }

  // =============================
  // Popular City Match (icon tile)
  // =============================
  Map<String, String>? getPopularCityMatch(String query) {
    for (var c in popularCities) {
      if (c["name"]!.toLowerCase().contains(query.toLowerCase())) {
        return c;
      }
    }
    return null;
  }

  // =============================
  // Pagination loader
  // =============================
  Future<void> loadPaginatedCities() async {
    if (isLoading || !hasMore || isSearching) return;

    setState(() => isLoading = true);

    final url = "$baseUrl/cities-paginated?page=$currentPage";
    final res = await http.get(Uri.parse(url));

    if (res.statusCode == 200) {
      final decoded = jsonDecode(res.body);

      List<dynamic> list = decoded["data"];

      setState(() {
        cities.addAll(list.map((city) => city["name"].toString()));
        hasMore = decoded["current_page"] < decoded["last_page"];
        currentPage++;
      });
    }

    setState(() => isLoading = false);
  }

  // =============================
  // Search Logic (AUTO PRIORITY)
  // =============================
  Future<void> searchCities(String q) async {
    if (q.isEmpty) {
      setState(() {
        isSearching = false;
        topResult = null;
        cities.clear();
        currentPage = 1;
        hasMore = true;
      });
      await loadPaginatedCities();
      return;
    }

    setState(() => isSearching = true);

    // STEP 1 → Check for popular city match
    final popularMatch = getPopularCityMatch(q);
    topResult = popularMatch != null ? popularMatch["name"]! : null;

    // STEP 2 → Backend search
    final url = "$baseUrl/cities-search?q=$q";
    final res = await http.get(Uri.parse(url));

    List<String> backendCities = [];

    if (res.statusCode == 200) {
      final decoded = jsonDecode(res.body);
      backendCities = decoded.map<String>((c) => c["name"].toString()).toList();
    }

    // STEP 3 → Final list (top result first)
    List<String> finalList = [];

    if (topResult != null) {
      finalList.add(topResult!);
    } else if (backendCities.isNotEmpty) {
      // If city NOT in popular list → show first API result as topResult
      topResult = backendCities.first;
      finalList.add(topResult!);
      backendCities.removeAt(0);
    }

    // Add remaining backend results
    finalList.addAll(backendCities);

    setState(() {
      cities = finalList;
      hasMore = false;
    });
  }

  // =============================
  // Select City
  // =============================
  void _selectCity(String city) {
    Navigator.pop(context, city);
  }

  // =============================
  // Popular icon builder
  // =============================
  Widget _cityIcon(String asset, String label) {
    return Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 6),
            ],
          ),
          padding: const EdgeInsets.all(10),
          child: Image.asset(asset, fit: BoxFit.contain),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  // =============================
  // Get Current Location
  // =============================
  Future<void> _getCurrentCity() async {
    bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Enable location services")));
      return;
    }

    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Location permission denied")),
        );
        return;
      }
    }

    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    List<Placemark> marks = await placemarkFromCoordinates(
      pos.latitude,
      pos.longitude,
    );

    if (marks.isNotEmpty) {
      Navigator.pop(context, marks.first.locality ?? "Unknown City");
    }
  }

  // =============================
  // UI STARTS HERE
  // =============================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFFEDE8D0),

      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "Select your city",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ==============================
            // STATIC CONTENT
            // ==============================
            SliverToBoxAdapter(
              child: Column(
                children: [
                  // 🔍 SEARCH
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: _searchController,
                      onChanged: searchCities,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: "Search for your city",
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),

                  // 📍 LOCATION BUTTON
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: InkWell(
                      onTap: _getCurrentCity,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.my_location, color: Colors.orange),
                            SizedBox(width: 8),
                            Text(
                              "Use my current location",
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.orange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ⭐ POPULAR CITIES
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: const Text(
                      "POPULAR CITIES",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black54,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ⭐ GRID
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: popularCities.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            mainAxisExtent: 110,
                          ),
                      itemBuilder: (context, index) {
                        final c = popularCities[index];
                        return GestureDetector(
                          onTap: () => _selectCity(c["name"]!),
                          child: _cityIcon(c["asset"]!, c["name"]!),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 16),
                  const Divider(),
                ],
              ),
            ),

            // ==============================
            // SEARCH RESULTS + TOP RESULT
            // ==============================
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index >= cities.length) {
                  if (!hasMore) return const SizedBox.shrink();
                  loadPaginatedCities();
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final city = cities[index];

                // POPULAR CITY TILE (WITH ICON)
                final popMatch = popularCities.firstWhere(
                  (c) => c["name"] == city,
                  orElse: () => {},
                );

                if (popMatch.isNotEmpty) {
                  return Column(
                    children: [
                      ListTile(
                        leading: Image.asset(popMatch["asset"]!, width: 32),
                        title: Text(
                          popMatch["name"]!,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () => _selectCity(city),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                }

                // NORMAL TEXT TILE
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.location_city_outlined),
                      title: Text(city),
                      onTap: () => _selectCity(city),
                    ),
                    const Divider(height: 1),
                  ],
                );
              }, childCount: cities.length + 1),
            ),
          ],
        ),
      ),
    );
  }
}
