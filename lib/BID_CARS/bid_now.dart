import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/BID_CARS/place_bid_page.dart';
import 'package:share_plus/share_plus.dart';
import 'package:morya_cars/theme/app_theme.dart';

class BidNowPage extends StatefulWidget {
  final int auctionId;

  const BidNowPage({super.key, required this.auctionId});

  @override
  State<BidNowPage> createState() => _BidNowPageState();
}

class _BidNowPageState extends State<BidNowPage> {
  static const String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  Map<String, dynamic>? auctionData;
  Map<String, dynamic>? car;
  Map<String, dynamic>? fullCarData;

  List<dynamic> carImages = [];
  bool loadingImages = true;

  double currentBid = 0.0;

  Duration remaining = Duration.zero;
  bool isLoading = true;

  Timer? timer;
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _fetchAuctionDetails();
  }

  @override
  void dispose() {
    timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------
  // FETCH AUCTION DETAILS
  // ----------------------------------------------------------
  Future<void> _fetchAuctionDetails() async {
    final url = Uri.parse("$baseUrl/auctions/${widget.auctionId}");

    try {
      final res = await http.get(url).timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) {
        _error("Failed to load auction details");
        setState(() => isLoading = false);
        return;
      }

      final decoded = jsonDecode(res.body);
      auctionData = decoded["data"];
      car = auctionData!["car_listing"];

      if (car == null) {
        _error("Car data missing.");
        setState(() => isLoading = false);
        return;
      }

      currentBid =
          double.tryParse(
            auctionData!["final_price"]?.toString() ??
                auctionData!["base_price"].toString(),
          ) ??
          0.0;

      // Fetch full car details (images + specs)
      _loadCarDetails(car!["id"]);

      // Auction Timer
      final endTime =
          DateTime.tryParse(auctionData!["end_at"]) ?? DateTime.now();
      _startTimer(endTime);
    } catch (e) {
      _error("Error loading auction: $e");
    }

    setState(() => isLoading = false);
  }

  // ----------------------------------------------------------
  // LOAD FULL CAR DETAILS (/car-listings/{id})
  // ----------------------------------------------------------
  Future<void> _loadCarDetails(int carListingId) async {
    final url = Uri.parse("$baseUrl/car-listings/$carListingId");

    try {
      final res = await http.get(url);

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        fullCarData = decoded["data"];
        carImages = fullCarData!["images"] ?? [];
      }
    } catch (_) {}

    loadingImages = false;
    setState(() {});
  }

  // ----------------------------------------------------------
  // TIMER
  // ----------------------------------------------------------
  void _startTimer(DateTime end) {
    timer?.cancel();

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final diff = end.difference(DateTime.now());
      if (!mounted) return;

      if (diff.isNegative) {
        setState(() => remaining = Duration.zero);
        timer?.cancel();
        return;
      }

      setState(() => remaining = diff);
    });
  }

  // ----------------------------------------------------------
  void _error(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return "${d.inDays} d : ${two(d.inHours % 24)} h : "
        "${two(d.inMinutes % 60)} m : "
        "${two(d.inSeconds % 60)} s";
  }

  String _img(String path) => "https://mobileapp.moryacars.in/storage/$path";

  // ----------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: _buildAppBar(),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : car == null
          ? const Center(child: Text("Car data unavailable"))
          : _buildBody(),
    );
  }

  // ----------------------------------------------------------
  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xFFEDE8D0),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
        onPressed: () => Navigator.pop(context, currentBid),
      ),
      title: const Text(
        "Auction Details",
        style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
      ),
      centerTitle: true,
      actions: [
        IconButton(
          icon: const Icon(Icons.share_outlined, color: Colors.black),
          onPressed: () {
            Share.share(
              "Check out this ${car!["make"]} ${car!["model"]} on Morya Cars!",
            );
          },
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _carousel(),
          const SizedBox(height: 15),
          _buildIndicators(),
          const SizedBox(height: 25),

          _titleSection(),
          const SizedBox(height: 25),

          _timerSection(),
          const SizedBox(height: 25),

          _currentBidSection(),
          const SizedBox(height: 20),

          if (fullCarData != null) _carDetailsSection(),
          const SizedBox(height: 25),

          _bidButton(),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // IMAGE CAROUSEL
  // ----------------------------------------------------------
  Widget _carousel() {
    return Container(
      height: 250,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.black12,
      ),
      child: loadingImages
          ? const Center(child: CircularProgressIndicator())
          : (carImages.isEmpty
                ? const Center(child: Icon(Icons.image_not_supported, size: 60))
                : PageView.builder(
                    controller: _pageController,
                    itemCount: carImages.length,
                    onPageChanged: (i) => setState(() => _currentPage = i),
                    itemBuilder: (_, i) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                          _img(carImages[i]["image_path"]),
                          fit: BoxFit.cover,
                        ),
                      );
                    },
                  )),
    );
  }

  // ----------------------------------------------------------
  Widget _buildIndicators() {
    if (carImages.length <= 1) return const SizedBox();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        carImages.length,
        (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          height: 8,
          width: _currentPage == i ? 22 : 8,
          decoration: BoxDecoration(
            color: _currentPage == i ? AppTheme.primaryColor : Colors.black38,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  Widget _titleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "${car!["make"]} ${car!["model"]}",
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "Year: ${car!["year"]}",
          style: const TextStyle(fontSize: 16, color: Colors.black54),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  Widget _timerSection() {
    final ended = remaining.inSeconds <= 0;

    return Column(
      children: [
        const Text(
          "Auction Timer",
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          ended ? "Auction Ended" : _formatDuration(remaining),
          style: TextStyle(
            color: ended ? Colors.grey : Colors.red,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  Widget _currentBidSection() {
    return Column(
      children: [
        const Text(
          "Current Highest Bid",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "₹ ${currentBid.toStringAsFixed(0)}",
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // FULL CAR DETAILS SECTION (LIKE CAR DETAILS PAGE)
  // ----------------------------------------------------------
  Widget _carDetailsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Car Details",
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5A4632),
          ),
        ),
        const SizedBox(height: 15),

        _detailsGrid(),
      ],
    );
  }

  Widget _detailsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      children: [
        _infoIcon(
          Icons.speed_outlined,
          "KM Driven",
          "${fullCarData!["km_driven"]} km",
        ),
        _infoIcon(
          Icons.local_gas_station_outlined,
          "Fuel",
          fullCarData!["fuel_type"],
        ),
        _infoIcon(
          Icons.settings_outlined,
          "Transmission",
          fullCarData!["transmission"],
        ),
        _infoIcon(
          Icons.calendar_today_outlined,
          "Year",
          fullCarData!["year"].toString(),
        ),
        _infoIcon(
          Icons.directions_car_filled_outlined,
          "Body Type",
          fullCarData!["body_type"],
        ),
        _infoIcon(
          Icons.warning_amber_rounded,
          "Accident",
          fullCarData!["accident"],
        ),
        _infoIcon(Icons.color_lens_outlined, "Color", fullCarData!["color"]),
        _infoIcon(
          Icons.person_outline,
          "Owner Count",
          fullCarData!["owner_count"].toString(),
        ),
        _infoIcon(
          Icons.location_city_outlined,
          "City",
          fullCarData!["location_city"],
        ),
        _infoIcon(
          Icons.flag_outlined,
          "Reg. State",
          fullCarData!["registration_state"],
        ), // 🔥 Only state
      ],
    );
  }

  Widget _infoIcon(IconData icon, String title, String value) {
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

  // ----------------------------------------------------------
  Widget _bidButton() {
    final ended = remaining.inSeconds <= 0;

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: ended
            ? null
            : () async {
                final newBid = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlaceBidPage(
                      auctionId: widget.auctionId,
                      carListingId: car!["id"],
                      currentBid: currentBid,
                    ),
                  ),
                );

                if (newBid != null) {
                  setState(() => currentBid = newBid);
                }
              },
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: AppTheme.primaryColor,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Text(
          "PLACE BID",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
