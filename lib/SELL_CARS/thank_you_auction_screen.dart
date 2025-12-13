import 'package:flutter/material.dart';
import 'package:morya_cars/BID_CARS/bid_listed_car_page.dart';
import 'package:morya_cars/theme/app_theme.dart';

class ThankYouAuctionScreen extends StatelessWidget {
  const ThankYouAuctionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.handshake_rounded,
                size: 100, color: AppTheme.primaryColor),

            const SizedBox(height: 20),

            const Text(
              "Your Car is Now Ready for Auction!",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                color: Color(0xFF5A4632),
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              "Thank you for choosing Morya Cars for auctioning your premium vehicle.\n\n"
              "Our expert team will review your details and activate the auction once approved.\n\n"
              "We appreciate your trust in our seamless and transparent auction process.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.5,
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const BidListedCarPage()),
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text(
                  "Go to Auction Dashboard",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}
