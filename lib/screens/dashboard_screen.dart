import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/BID_CARS/bid_listed_car_page.dart';
import 'package:morya_cars/PURCHASE_HISTORY/my_car.dart';
import 'package:morya_cars/SELL_CARS/sell_listed_car_page.dart';
import 'package:morya_cars/SELL_CARS/sell_page.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/screens/side_drawer.dart';
import 'package:morya_cars/SELL_CARS/book_now.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:morya_cars/SUBSCRIPTION/SubscriptionPage.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  // IMAGE PATHS FOR THE 4 GRID CARDS
  String buyCarsImg = "assets/buy.png";
  String liveAuctionsImg = "assets/new.png";
  String myListingsImg = "assets/mycar.png";
  String subscriptionImg = "assets/sub.png";

  int _selectedIndex = 0;
  String mobileNumber = "+91 8910795000";

  // City text shown in top minimal header
  String userCity = "Detecting...";

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  // Banner controller + timer (autoplay)
  final PageController _bannerController = PageController(
    viewportFraction: 0.94,
  );
  int _currentBanner = 0;
  Timer? _bannerTimer;

  // Cached future to avoid repeated API calls
  Future<List<dynamic>>? _carsFuture;

  // Banner items (2 slides: Auctions + Sell). Network images used as fallback.
  final List<_BannerItem> _bannerItems = [
    _BannerItem(
      title: "Live Auctions",
      subtitle: "Join active auctions now",
      imageUrl: "assets/c1.png",
      routeType: _BannerRouteType.auction,
    ),
    _BannerItem(
      title: "Find Perfect Cars",
      subtitle: "Luxury, inspected & ready to drive",
      imageUrl: "assets/c2.png",
      routeType: _BannerRouteType.sell,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // start banner autoplay
    _startAutoSlide();

    // start fetching city and cached cars
    _fetchCityFromGPS();
    _carsFuture = fetchCars();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  // ---------------- Location & Reverse Geocoding (Dynamic District Search) ----------------
  Future<void> _fetchCityFromGPS() async {
    try {
      // 1. Permission Checks
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => userCity = "Loc Disabled");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) setState(() => userCity = "Perm Denied");
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => userCity = "Perm Denied");
        return;
      }

      // 2. Get Position
      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 5),
      );

      // 3. Get ALL address variations for this coordinate
      List<Placemark> placemarks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );

      String detectedName = "Unknown";

      if (placemarks.isNotEmpty) {
        // STRATEGY: The API returns a list. Index 0 is the house/street.
        // Somewhere in the list (Index 1, 2, or 3) is the District.

        Placemark? districtEntry;
        Placemark? nonDivisionEntry;

        // Search 1: Look for an entry that explicitly says "District" in subAdministrativeArea
        // This is the most accurate way to find "Palghar" vs "Vasai" vs "Konkan"
        for (var p in placemarks) {
          if (p.subAdministrativeArea != null &&
              p.subAdministrativeArea!.contains("District")) {
            districtEntry = p;
            break;
          }
        }

        // Search 2: If no "District" keyword found, find any subAdmin that is NOT a "Division"
        if (districtEntry == null) {
          for (var p in placemarks) {
            String? sa = p.subAdministrativeArea;
            if (sa != null && sa.isNotEmpty && !sa.contains("Division")) {
              nonDivisionEntry = p;
              break;
            }
          }
        }

        // DECISION LOGIC
        if (districtEntry != null) {
          // We found "Palghar District" or "Thane District"
          detectedName = districtEntry.subAdministrativeArea!;
        } else if (nonDivisionEntry != null) {
          // We found a region that isn't a Division
          detectedName = nonDivisionEntry.subAdministrativeArea!;
        } else {
          // Fallback to the city name (Locality) of the first result
          detectedName =
              placemarks.first.locality ??
              placemarks.first.subAdministrativeArea ??
              "India";
        }

        // 4. Final Formatting (Dynamic cleanup)
        // Remove the word "District" so "Palghar District" becomes "Palghar"
        // Case-insensitive replacement
        detectedName = detectedName.replaceAll(
          RegExp(r' District', caseSensitive: false),
          "",
        );

        // Remove "Division" if it somehow slipped through
        detectedName = detectedName.replaceAll(
          RegExp(r' Division', caseSensitive: false),
          "",
        );

        if (mounted) setState(() => userCity = detectedName);
      } else {
        if (mounted) setState(() => userCity = "Unknown");
      }
    } catch (e) {
      debugPrint("Location error: $e");
      if (mounted) setState(() => userCity = "Set Location");
    }
  }

  // ---------------- Banner auto-slide ----------------
  void _startAutoSlide() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerController.hasClients && _bannerItems.isNotEmpty) {
        final next = (_currentBanner + 1) % _bannerItems.length;
        _bannerController.animateToPage(
          next,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  // ---------------- API: fetch cars ----------------
  Future<List<dynamic>> fetchCars() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/car-listings'),
        headers: {"Accept": "application/json"},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        List<dynamic> allCars = [];

        if (data['data'] is List) {
          allCars = data['data'];
        } else if (data['data'] is Map && data['data']['data'] is List) {
          allCars = data['data']['data'];
        }

        // ✅ FILTER: RETURN ONLY APPROVED CARS
        return allCars.where((car) => car["status"] == "approved").toList();
      } else {
        throw Exception("Failed to load cars");
      }
    } catch (e) {
      debugPrint("Error fetching cars: $e");
      return [];
    }
  }

  void _updateMobileNumber(String newNumber) =>
      setState(() => mobileNumber = newNumber);

  void _onItemTapped(int index) => setState(() => _selectedIndex = index);

  // ---------------- UI Helper Widgets ----------------

  Widget _buildTopRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: Color(0xFF5A4632)),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () {
                // On ANY tap, retry permission + location fetch
                setState(() => userCity = "Detecting...");
                _fetchCityFromGPS();
              },
              child: Text(
                userCity,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF5A4632),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBannerSlider() {
    const double bannerHeight = 220.0;

    return SizedBox(
      height: bannerHeight,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _bannerController,
              itemCount: _bannerItems.length,
              onPageChanged: (index) {
                setState(() => _currentBanner = index);
              },
              itemBuilder: (context, index) {
                final item = _bannerItems[index];
                return GestureDetector(
                  onTap: () async {
                    if (item.routeType == _BannerRouteType.auction) {
                      // Auction banner clicked → check subscription
                      bool allowed = await hasActiveSubscription();

                      if (!allowed) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Subscribe to join Live Auctions."),
                            backgroundColor: Colors.red,
                          ),
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SubscriptionPage(),
                          ),
                        );
                        return;
                      }

                      // ALLOWED → Go to Auctions
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => BidListedCarPage()),
                      );
                    } else {
                      // Sell banner clicked
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SellListedCarPage()),
                      );
                    }
                  },

                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12.0,
                      vertical: 6.0,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              item.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.brown.shade200,
                                  child: const Center(
                                    child: Icon(
                                      Icons.directions_car,
                                      size: 48,
                                      color: Colors.white,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          Container(color: Colors.black.withOpacity(0.18)),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            right: 12,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 22, // 🔥 BIG TITLE
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withOpacity(
                                              0.7,
                                            ),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(height: 4),
                                    Text(
                                      item.subtitle,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.9),
                                        fontSize: 15, // 🔥 BIG SUBTITLE
                                        fontWeight: FontWeight.w500,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withOpacity(
                                              0.6,
                                            ),
                                            blurRadius: 5,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Icon(
                                  Icons.arrow_forward_ios,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_bannerItems.length, (i) {
              final selected = i == _currentBanner;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: selected ? 18 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primaryColor
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<bool> hasActiveSubscription() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    int? activePlanId = prefs.getInt("active_plan_id");
    return activePlanId != null;
  }

  Widget _buildSellCardCompact() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SellCarPage()),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          decoration: BoxDecoration(
            color: Colors.brown.shade50,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black12.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Sell Your Car",
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "Get the best price for your car instantly.",
                      style: TextStyle(color: Colors.black87),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SellCarPage()),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.black,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        "Get Price Estimate",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.car_repair,
                  size: 44,
                  color: Colors.brown,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFourGridBlocks() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        height: 500,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),

        // STACK: watermark behind + cards in front
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 🔥 Transparent center logo
            Opacity(
              opacity: 0.3, // adjust transparency as needed
              child: Image.asset(
                "assets/logo.png",
                height: 100,
                width: 100,
                fit: BoxFit.contain,
              ),
            ),

            // 🔥 Grid of 4 cards on top
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 40, //Do changes here
              childAspectRatio: 0.78,
              children: [
                _buildBigGridItem("Buy Cars", buyCarsImg, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SellListedCarPage()),
                  );
                }),
                _buildBigGridItem("Live Auctions", liveAuctionsImg, () async {
                  bool allowed = await hasActiveSubscription();

                  if (!allowed) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Please subscribe to access Auctions."),
                        backgroundColor: Colors.red,
                      ),
                    );
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SubscriptionPage(),
                      ),
                    );
                    return;
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BidListedCarPage()),
                  );
                }),

                _buildBigGridItem("My Listings", myListingsImg, () async {
                  final prefs = await SharedPreferences.getInstance();
                  int? userId = prefs.getInt("user_id");

                  if (userId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Please login again")),
                    );
                    return;
                  }

                  // Use NEW BACKEND API
                  final response = await http.get(
                    Uri.parse("$baseUrl/car-listings/user/$userId"),
                    headers: {"Accept": "application/json"},
                  );

                  if (response.statusCode != 200) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Unable to load your listings"),
                      ),
                    );
                    return;
                  }

                  final decoded = jsonDecode(response.body);
                  final List cars = decoded["data"] ?? [];

                  if (cars.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("You have no listings yet")),
                    );
                    return;
                  }

                  // Take first car or later we will show full list page
                  int carId = cars[0]["id"];

                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => MyCarPage()),
                  );
                }, extraTop: 25),

                _buildBigGridItem("Subscription", subscriptionImg, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubscriptionPage(),
                    ),
                  );
                }, extraTop: 25),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBigGridItem(
    String title,
    String imagePath,
    VoidCallback onTap, {
    double extraTop = 0,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.only(top: extraTop), // 🔥 dynamic vertical gap
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AspectRatio(
              aspectRatio: 1.08,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(imagePath, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF4A3B2C),
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleBlock({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // IMAGE ONLY (no background container)
          SizedBox(
            height: 70,
            width: 70,
            child: Image.asset("assets/new.png", fit: BoxFit.contain),
          ),

          const SizedBox(height: 6),

          // Text below image
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black, // strong visible text
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLatestCarsList() {
    return SizedBox(
      height: 260,
      child: FutureBuilder<List<dynamic>>(
        future: _carsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                "Error loading cars",
                style: TextStyle(color: Colors.red),
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text(
                "No cars available.",
                style: TextStyle(color: Colors.black54),
              ),
            );
          }

          final cars = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: cars.length,
            itemBuilder: (context, index) {
              return _LatestCarCard(car: cars[index]); // 🔥 USE OPTION 2 CARD
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Transform.translate(
          offset: const Offset(-20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/logo.png',
                height: 36,
                errorBuilder: (c, s, e) => const SizedBox.shrink(),
              ),
              const SizedBox(width: 8),
              Text(
                "MORYA AUTO HUB",
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
      drawer: SideDrawer(
        mobileNumber: mobileNumber,
        onMobileNumberChanged: _updateMobileNumber,
        onBottomNaviItemTapped: _onItemTapped,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildTopRow(),
              const SizedBox(height: 8),
              _buildBannerSlider(),
              const SizedBox(height: 14),
              _buildSellCardCompact(),
              const SizedBox(height: 14),
              _buildFourGridBlocks(),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Buy Car",
                      style: TextStyle(
                        color: Colors.brown.shade900,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => SellListedCarPage()),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.primaryColor,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "View all cars",
                              style: TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Icon(
                              Icons.arrow_forward_ios,
                              size: 13,
                              color: AppTheme.primaryColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _buildLatestCarsList(),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFEDE8D0),
          border: Border(top: BorderSide(color: Colors.black12, width: 0.5)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildBottomItem(Icons.home, "Home", 0),
            _buildBottomItem(Icons.build_circle_outlined, "Services", 1),
            _buildBottomItem(Icons.receipt_long, "Bid Details", 2),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomItem(IconData icon, String label, int index) {
    final selected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: selected ? AppTheme.primaryColor : Colors.black54,
            size: 26,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: selected ? AppTheme.primaryColor : Colors.black45,
              fontWeight: selected ? FontWeight.bold : FontWeight.w400,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestCarCard extends StatefulWidget {
  final dynamic car;
  const _LatestCarCard({required this.car});

  @override
  State<_LatestCarCard> createState() => _LatestCarCardState();
}

class _LatestCarCardState extends State<_LatestCarCard> {
  List images = [];
  bool loadingImages = true;

  @override
  void initState() {
    super.initState();
    fetchImages();
  }

  String formatIndianPrice(dynamic value) {
    if (value == null) return "--";

    double amount = double.tryParse(value.toString()) ?? 0;

    if (amount >= 10000000) {
      // Crores (≥ 1 crore)
      double crore = amount / 10000000;
      String formatted = crore % 1 == 0
          ? crore.toInt().toString()
          : crore.toStringAsFixed(1);
      return "$formatted Cr";
    } else if (amount >= 100000) {
      // Lakhs (≥ 1 lakh)
      double lakh = amount / 100000;
      String formatted = lakh % 1 == 0
          ? lakh.toInt().toString()
          : lakh.toStringAsFixed(1);
      return "$formatted Lakh";
    } else if (amount >= 1000) {
      // Thousands with Indian commas
      return _formatWithIndianCommas(amount.toInt());
    } else {
      return amount.toInt().toString();
    }
  }

  String _formatWithIndianCommas(int number) {
    String numStr = number.toString();
    if (numStr.length <= 3) return numStr;

    String lastThree = numStr.substring(numStr.length - 3);
    String other = numStr.substring(0, numStr.length - 3);

    // Add comma after every 2 digits for the remaining part
    var result = "";
    while (other.length > 2) {
      result = ",${other.substring(other.length - 2)}$result";
      other = other.substring(0, other.length - 2);
    }

    return "$other$result,$lastThree";
  }

  Future<void> fetchImages() async {
    final id = widget.car['id'];

    try {
      final res = await http.get(
        Uri.parse("https://mobileapp.moryacars.in/api/v1/car-listings/$id"),
        headers: {"Accept": "application/json"},
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          images = data['data']['images'] ?? [];
        });
      }
    } catch (e) {
      print("Error loading car images: $e");
    }

    setState(() => loadingImages = false);
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.car;

    final List<String> imageUrls = images.isNotEmpty
        ? images.map((img) {
            final path = img['image_path'] ?? img['image'];
            return "https://mobileapp.moryacars.in/storage/$path";
          }).toList()
        : ["https://mobileapp.moryacars.in/assets/logo.png"];

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BookNowPage(carId: car['id'])),
      ),
      child: Container(
        width: 200,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black12.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // IMAGE
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: SizedBox(
                height: 120,
                width: double.infinity,
                child: loadingImages
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.amber),
                      )
                    : Image.network(
                        imageUrls.first,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) {
                          return Container(
                            color: Colors.brown.shade200,
                            child: const Center(
                              child: Icon(
                                Icons.directions_car,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),

            // INFO
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${car['year']} ${car['make']} ${car['model']}",
                    style: TextStyle(
                      color: Colors.brown.shade900,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "₹ ${formatIndianPrice(car['price'])}",
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.speed, size: 14, color: Colors.brown.shade700),
                      const SizedBox(width: 6),
                      Text(
                        "${car['km_driven']} km",
                        style: TextStyle(
                          color: Colors.brown.shade700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.local_gas_station,
                        size: 14,
                        color: Colors.brown.shade700,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        car['fuel_type'] ?? '-',
                        style: TextStyle(
                          color: Colors.brown.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String cleanPrice(String price) {
    // remove anything after decimal
    if (price.contains(".")) {
      return price.split(".").first;
    }
    return price;
  }
}

enum _BannerRouteType { auction, sell }

class _BannerItem {
  final String title;
  final String subtitle;
  final String imageUrl;
  final _BannerRouteType routeType;

  const _BannerItem({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.routeType,
  });
}
