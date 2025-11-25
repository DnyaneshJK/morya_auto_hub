import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:morya_cars/theme/app_theme.dart';
import 'package:morya_cars/bid.dart';

class PlaceBidPage extends StatefulWidget {
  final String brand;
  final String model;
  final String year;
  final String kmDriven;
  final String fuelType;
  final List<String> imagePaths;
  final double initialPrice;

  const PlaceBidPage({
    super.key,
    required this.brand,
    required this.model,
    required this.year,
    required this.kmDriven,
    required this.fuelType,
    required this.imagePaths,
    required this.initialPrice,
  });

  @override
  State<PlaceBidPage> createState() => _PlaceBidPageState();
}

class _PlaceBidPageState extends State<PlaceBidPage> {
  final PageController _pageController = PageController();
  final TextEditingController _bidController = TextEditingController();
  int _currentPage = 0;
  bool isFavorite = false;

  late double highestBid;
  late List<Bid> bids;

  @override
  void initState() {
    super.initState();
    bids = [Bid(bidderName: 'Starting Bid', amount: widget.initialPrice)];
    _sortBids();
  }

  void _sortBids() {
    bids.sort((a, b) => b.amount.compareTo(a.amount));
    highestBid = bids.first.amount;
  }

  void _placeBid() {
    final enteredBid = double.tryParse(_bidController.text);
    if (enteredBid == null || enteredBid <= highestBid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Your bid must be higher than ₹${highestBid.toStringAsFixed(2)}",
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      bids.add(Bid(bidderName: "You", amount: enteredBid));
      _sortBids();
    });

    _bidController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0), // Beige
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF5A4632)),
          onPressed: () => Navigator.pop(context, highestBid),
        ),
        title: Text(
          "${widget.brand} ${widget.model}",
          style: const TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Color(0xFF5A4632)),
            onPressed: () {},
          ),
          IconButton(
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: AppTheme.primaryColor,
            ),
            onPressed: () => setState(() => isFavorite = !isFavorite),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // MEDIA CAROUSEL
            _buildMediaCarousel(),
            const SizedBox(height: 10),
            if (widget.imagePaths.length > 1) _buildIndicators(),
            const SizedBox(height: 16),

            // TITLE
            Text(
              "${widget.year} ${widget.brand} ${widget.model}",
              style: const TextStyle(
                color: Color(0xFF5A4632),
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 20),

            // CURRENT BID
            const Text(
              "Current Bid Price",
              style: TextStyle(color: Colors.black54, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Text(
              "₹${highestBid.toStringAsFixed(2)}",
              style: TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 30,
                fontWeight: FontWeight.w900,
              ),
            ),

            const SizedBox(height: 20),

            // BID HISTORY
            _buildBidList(),

            const SizedBox(height: 20),

            // INPUT FIELD
            _buildBidInput(),

            const SizedBox(height: 18),

            // PLACE BID BUTTON
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _placeBid,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "PLACE BID",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ------------------ MEDIA CAROUSEL ------------------
  Widget _buildMediaCarousel() {
    return Container(
      height: 230,
      decoration: BoxDecoration(
        color: const Color(0xFF5A4632).withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: PageView.builder(
        controller: _pageController,
        itemCount: widget.imagePaths.length,
        onPageChanged: (i) => setState(() => _currentPage = i),
        itemBuilder: (_, i) => _MediaItem(filePath: widget.imagePaths[i]),
      ),
    );
  }

  // ------------------ INDICATORS ------------------
  Widget _buildIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(widget.imagePaths.length, (i) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 8,
          width: i == _currentPage ? 24 : 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: i == _currentPage ? AppTheme.primaryColor : Colors.black38,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  // ------------------ BID LIST ------------------
  Widget _buildBidList() {
    return Container(
      height: 150,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      child: ListView.builder(
        itemCount: bids.length,
        itemBuilder: (_, i) {
          final bid = bids[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  bid.bidderName,
                  style: const TextStyle(
                    color: Color(0xFF5A4632),
                    fontSize: 16,
                  ),
                ),
                Text(
                  "₹${bid.amount.toStringAsFixed(2)}",
                  style: TextStyle(
                    color: AppTheme.primaryColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ------------------ INPUT FIELD ------------------
  Widget _buildBidInput() {
    return TextField(
      controller: _bidController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(color: Colors.black, fontSize: 18),
      decoration: InputDecoration(
        hintText: "Enter your bid price...",
        hintStyle: const TextStyle(color: Colors.black45),
        filled: true,
        fillColor: Colors.white,
        prefixText: "₹ ",
        prefixStyle: TextStyle(
          color: AppTheme.primaryColor,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

// ------------------ MEDIA ITEM (IMAGE + VIDEO) ------------------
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
    final ext = widget.filePath.toLowerCase();
    _isVideo = ['.mp4', '.mov', '.avi', '.mkv'].any((s) => ext.endsWith(s));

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

  void _toggle() {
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
                          size: 60,
                          color: Colors.white.withOpacity(0.8),
                        ),
                        onPressed: _toggle,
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
