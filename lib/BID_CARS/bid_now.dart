import 'dart:io';
import 'package:flutter/material.dart';
import 'package:morya_cars/BID_CARS/place_bid_page.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:morya_cars/theme/app_theme.dart';

class BidNowPage extends StatefulWidget {
  final String brand;
  final String model;
  final String carNumber;
  final String year;
  final String transmission;
  final String fuelType;
  final String kmDriven;
  final String logoPath;
  final List<String> filePaths;
  final String price;
  final String? location;
  final String? ownershipInfo;
  final String? insuranceInfo;
  final String? accidentHistory;

  const BidNowPage({
    super.key,
    required this.brand,
    required this.model,
    required this.carNumber,
    required this.year,
    required this.transmission,
    required this.fuelType,
    required this.kmDriven,
    required this.logoPath,
    required this.filePaths,
    required this.price,
    this.location,
    this.ownershipInfo,
    this.insuranceInfo,
    this.accidentHistory,
  });

  @override
  State<BidNowPage> createState() => _BidNowPageState();
}

class _BidNowPageState extends State<BidNowPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool isFavorite = false;
  late double currentPriceValue;

  @override
  void initState() {
    super.initState();
    currentPriceValue =
        double.tryParse(widget.price.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0.0;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // NEW THEME
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF5A4632)),
          onPressed: () => Navigator.pop(context, currentPriceValue),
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
              Share.share(
                "Check this ${widget.brand} ${widget.model} available at ₹${widget.price}",
              );
            },
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMediaCarousel(),
            const SizedBox(height: 10),
            if (widget.filePaths.length > 1) _buildPageIndicators(),
            const SizedBox(height: 20),

            // TITLE
            Text(
              "${widget.brand} ${widget.model}",
              style: const TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 4),
            Text(
              widget.carNumber,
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

            // CURRENT PRICE
            Center(
              child: Text(
                "₹ ${currentPriceValue.toStringAsFixed(2)}",
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),

            const SizedBox(height: 25),

            _buildButton("PLACE BID", AppTheme.primaryColor, Colors.black),
          ],
        ),
      ),
    );
  }

  // ---------------- MEDIA CAROUSEL ----------------
  Widget _buildMediaCarousel() {
    return Container(
      height: 230,
      decoration: BoxDecoration(
        color: const Color(0xFF5A4632).withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: widget.filePaths.isEmpty
          ? const Center(
              child: Icon(
                Icons.image_not_supported_outlined,
                color: Colors.black45,
                size: 50,
              ),
            )
          : Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  itemCount: widget.filePaths.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (_, index) =>
                      _MediaItem(filePath: widget.filePaths[index]),
                ),

                if (widget.filePaths.length > 1)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios,
                        color: Colors.black87,
                      ),
                      onPressed: () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeIn,
                      ),
                    ),
                  ),

                if (widget.filePaths.length > 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_forward_ios,
                        color: Colors.black87,
                      ),
                      onPressed: () => _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeIn,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  // ---------------- PAGE INDICATORS ----------------
  Widget _buildPageIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(widget.filePaths.length, (index) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 8,
          width: _currentPage == index ? 24 : 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: _currentPage == index
                ? AppTheme.primaryColor
                : Colors.black38,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  // ---------------- OVERVIEW GRID ----------------
  Widget _buildOverviewGrid() {
    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildInfoCard(Icons.speed_outlined, "KM Driven", widget.kmDriven),
        _buildInfoCard(
          Icons.local_gas_station_outlined,
          "Fuel",
          widget.fuelType,
        ),
        _buildInfoCard(
          Icons.settings_suggest_outlined,
          "Gear",
          widget.transmission,
        ),
        _buildInfoCard(
          Icons.person_outline,
          "Owner",
          widget.ownershipInfo ?? 'N/A',
        ),
        _buildInfoCard(Icons.calendar_today_outlined, "Year", widget.year),
        _buildInfoCard(
          Icons.location_on_outlined,
          "Location",
          widget.location ?? 'N/A',
        ),
        _buildInfoCard(
          Icons.shield_outlined,
          "Insurance",
          widget.insuranceInfo ?? 'N/A',
        ),
        _buildInfoCard(
          Icons.health_and_safety_outlined,
          "Accident",
          widget.accidentHistory ?? 'N/A',
        ),
      ],
    );
  }

  // ---------------- INFO CARD ----------------
  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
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

  // ---------------- BUTTON ----------------
  Widget _buildButton(String text, Color bgColor, Color textColor) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () async {
          final newBid = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PlaceBidPage(
                brand: widget.brand,
                model: widget.model,
                year: widget.year,
                kmDriven: widget.kmDriven,
                fuelType: widget.fuelType,
                imagePaths: widget.filePaths,
                initialPrice: currentPriceValue,
              ),
            ),
          );

          if (newBid != null && newBid is double) {
            setState(() => currentPriceValue = newBid);
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// ---------------- MEDIA ITEM ----------------
class _MediaItem extends StatefulWidget {
  final String filePath;

  const _MediaItem({required this.filePath});

  @override
  State<_MediaItem> createState() => _MediaItemState();
}

class _MediaItemState extends State<_MediaItem> {
  VideoPlayerController? _controller;
  bool _isVideo = false;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _isVideo = [
      '.mp4',
      '.mov',
      '.avi',
      '.mkv',
    ].any((ext) => widget.filePath.toLowerCase().endsWith(ext));

    if (_isVideo) {
      _controller = VideoPlayerController.file(File(widget.filePath))
        ..initialize().then((_) => setState(() {}))
        ..setLooping(true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_controller == null) return;
    setState(() {
      _isPlaying = !_isPlaying;
      _isPlaying ? _controller!.play() : _controller!.pause();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: _isVideo
          ? (_controller?.value.isInitialized ?? false)
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio: _controller!.value.aspectRatio,
                        child: VideoPlayer(_controller!),
                      ),
                      IconButton(
                        icon: Icon(
                          _isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_fill,
                          color: Colors.white.withOpacity(0.8),
                          size: 60,
                        ),
                        onPressed: _togglePlay,
                      ),
                    ],
                  )
                : const Center(
                    child: CircularProgressIndicator(color: Colors.amber),
                  )
          : Image.file(File(widget.filePath), fit: BoxFit.cover),
    );
  }
}
