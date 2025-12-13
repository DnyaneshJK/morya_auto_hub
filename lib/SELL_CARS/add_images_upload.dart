import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:morya_cars/SELL_CARS/car_price_result_screen.dart';

import 'SelectPrimaryImagePage.dart';

class AddImagesUpload extends StatefulWidget {
  final int listingId;
  final String baseUrl;
  final Color bgBeige;
  final Color accent;

  const AddImagesUpload({
    super.key,
    required this.listingId,
    required this.baseUrl,
    required this.bgBeige,
    required this.accent,
  });

  @override
  State<AddImagesUpload> createState() => _AddImagesUploadState();
}

class _AddImagesUploadState extends State<AddImagesUpload> {
  final ImagePicker _picker = ImagePicker();
  final List<File> selectedFiles = [];
  bool uploading = false;

  // PICK IMAGES
  Future<void> pickImages() async {
    final picked = await _picker.pickMultiImage(imageQuality: 80);

    if (picked != null && picked.isNotEmpty) {
      setState(() {
        selectedFiles.addAll(picked.map((e) => File(e.path)));
      });
    }
  }

  // UPLOAD IMAGES ONLY (Primary chosen next page)
  Future<void> uploadImages() async {
    if (selectedFiles.isEmpty) {
      return showMsg("Please select images", Colors.red);
    }

    setState(() => uploading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token") ?? "";

      if (token.isEmpty) {
        showMsg("No login token found!", Colors.red);
        setState(() => uploading = false);
        return;
      }

      final url = Uri.parse("${widget.baseUrl}/car-images/${widget.listingId}");
      print("🔵 UPLOAD URL → $url");

      final req = http.MultipartRequest("POST", url);
      req.headers.addAll({
        "Authorization": "Bearer $token",
        "Accept": "application/json",
      });

      for (File f in selectedFiles) {
        print("📸 Adding image → ${f.path}");
        req.files.add(await http.MultipartFile.fromPath("images[]", f.path));
      }

      print("📤 Sending request...");
      final resp = await req.send();

      final respBody = await resp.stream.bytesToString();
      print("🟣 UPLOAD RESPONSE STATUS → ${resp.statusCode}");
      print("🟣 UPLOAD RESPONSE BODY → $respBody");

      if (resp.statusCode != 200 && resp.statusCode != 201) {
        showMsg("Upload failed!", Colors.red);
        setState(() => uploading = false);
        return;
      }

      showMsg("Images uploaded successfully!", Colors.green);

      print("➡ Navigating to SelectPrimaryImagePage...");

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SelectPrimaryImagePage(
            carId: widget.listingId,
            baseUrl: widget.baseUrl,
            bgBeige: widget.bgBeige,
            accent: widget.accent,
          ),
        ),
      );
    } catch (e) {
      print("❌ ERROR OCCURRED → $e");
      showMsg("Error: $e", Colors.red);
    } finally {
      setState(() => uploading = false);
    }
  }

  void showMsg(String msg, Color color) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  // --------------------- UI -----------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.bgBeige,
      appBar: AppBar(
        backgroundColor: widget.accent,
        elevation: 0,
        title: const Text(
          "Upload Car Photos",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---------------- UPLOAD BOX ----------------
            GestureDetector(
              onTap: pickImages,
              child: Container(
                height: 140,
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: widget.accent.withOpacity(0.6),
                    style: BorderStyle.solid,
                    width: 2,
                  ),
                  color: widget.accent.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_rounded,
                        size: 40,
                        color: widget.accent,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Tap to Select Images",
                        style: TextStyle(
                          color: widget.accent,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ---------------- SELECTED IMAGES GRID ---------------
            if (selectedFiles.isNotEmpty)
              Text(
                "Selected Photos",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: widget.accent,
                ),
              ),

            const SizedBox(height: 10),

            if (selectedFiles.isNotEmpty)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(6),
                itemCount: selectedFiles.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemBuilder: (_, i) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(selectedFiles[i], fit: BoxFit.cover),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                setState(() => selectedFiles.removeAt(i));
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

            const SizedBox(height: 25),

            // ---------------- UPLOAD BUTTON ----------------
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: uploading ? null : uploadImages,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.accent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: uploading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(
                        Icons.cloud_upload_rounded,
                        color: Colors.white,
                      ),
                label: Text(
                  uploading ? "Uploading..." : "Upload & Continue",
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
            // ---------------- SKIP BUTTON (Luxury Outlined) ----------------
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: widget.accent, width: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          CarPriceResultScreen(carId: widget.listingId),
                    ),
                  );
                },
                child: Text(
                  "Skip & Continue",
                  style: TextStyle(
                    color: widget.accent,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
