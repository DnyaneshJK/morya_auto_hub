// Part 1 of 3 — MyCarDetailsPage (imports, state, init, backend helpers, save logic)

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MyCarDetailsPage extends StatefulWidget {
  final int carId;
  const MyCarDetailsPage({super.key, required this.carId});

  @override
  State<MyCarDetailsPage> createState() => _MyCarDetailsPageState();
}

class _MyCarDetailsPageState extends State<MyCarDetailsPage> {
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  Map<String, dynamic>? car;
  bool loading = true;
  bool saving = false;
  bool uploadingImages = false;

  // Controllers for editable fields
  final TextEditingController titleController = TextEditingController();
  final TextEditingController makeController = TextEditingController();
  final TextEditingController modelController = TextEditingController();
  final TextEditingController variantController = TextEditingController();
  final TextEditingController yearController = TextEditingController();
  final TextEditingController kmController = TextEditingController();
  final TextEditingController fuelController = TextEditingController();
  final TextEditingController transmissionController = TextEditingController();
  final TextEditingController colorController = TextEditingController();
  final TextEditingController priceController = TextEditingController();
  final TextEditingController regStateController = TextEditingController();
  final TextEditingController regCityController = TextEditingController();
  final TextEditingController regNumberController = TextEditingController();
  final TextEditingController descController = TextEditingController();
  final TextEditingController accidentController = TextEditingController();

  // Features mapping → DB column names
  final Map<String, String> featureMap = {
    "Sunroof": "has_sunroof",
    "Navigation": "has_navigation",
    "Parking Sensor": "has_parking_sensor",
    "Reverse Camera": "has_reverse_camera",
    "Airbags": "has_airbags",
    "ABS": "has_abs",
    "ESP": "has_esp",
  };
  Map<String, int> selectedFeatures = {};

  // Images
  List<Map<String, dynamic>> images = []; // each image object from backend
  final ImagePicker _picker = ImagePicker();
  final List<File> _pickedFiles = []; // new files before upload

  // -------------------- EDIT LIMIT LOGIC --------------------
  // Number of times user has saved changes for this car
  int editCount = 0;

  // If true, user cannot edit/save anymore
  bool editingLocked = false;

  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _initFeatureMapValues();
    _loadEditCount(); // <-- new: load saved edit count for this car
    fetchCarDetails();
  }

  void _initFeatureMapValues() {
    selectedFeatures = {for (var k in featureMap.keys) k: 0};
  }

  @override
  void dispose() {
    titleController.dispose();
    makeController.dispose();
    modelController.dispose();
    variantController.dispose();
    yearController.dispose();
    kmController.dispose();
    fuelController.dispose();
    transmissionController.dispose();
    colorController.dispose();
    priceController.dispose();
    regStateController.dispose();
    regCityController.dispose();
    regNumberController.dispose();
    descController.dispose();
    accidentController.dispose();
    super.dispose();
  }

  // ------------------- EDIT COUNT STORAGE -------------------

  Future<void> _loadEditCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      editCount = prefs.getInt("edit_count_${widget.carId}") ?? 0;
      editingLocked = editCount >= 2;
      setState(() {});
    } catch (e) {
      debugPrint("Failed to load edit count: $e");
    }
  }

  Future<void> _incrementEditCountAndMaybeLock() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      editCount++;
      await prefs.setInt("edit_count_${widget.carId}", editCount);
      if (editCount >= 2) editingLocked = true;
      setState(() {});
    } catch (e) {
      debugPrint("Failed to increment edit count: $e");
    }
  }

  // ------------------- BACKEND LOGIC (UNCHANGED) -------------------

  Future<void> fetchCarDetails() async {
    setState(() => loading = true);

    try {
      final resp = await http.get(
        Uri.parse('$baseUrl/car-listings/${widget.carId}'),
        headers: {"Accept": "application/json"},
      );

      if (resp.statusCode == 200) {
        final dynamic parsed = jsonDecode(resp.body);
        final data = (parsed is Map && parsed['data'] is Map)
            ? Map<String, dynamic>.from(parsed['data'])
            : <String, dynamic>{};

        // fill controllers
        titleController.text = data['title']?.toString() ?? '';
        makeController.text = data['make']?.toString() ?? '';
        modelController.text = data['model']?.toString() ?? '';
        variantController.text = data['variant']?.toString() ?? '';
        yearController.text = data['year']?.toString() ?? '';
        kmController.text = data['km_driven']?.toString() ?? '';
        fuelController.text = data['fuel_type']?.toString() ?? '';
        transmissionController.text = data['transmission']?.toString() ?? '';
        colorController.text = data['color']?.toString() ?? '';
        if (data['price'] != null && data['price'] != 0) {
          String clean = data['price']
              .toString()
              .replaceAll(",", "") // remove commas
              .replaceAll(".00", ""); // remove .00
          priceController.text = clean;
        }

        regStateController.text = data['registration_state']?.toString() ?? '';
        regCityController.text = data['registration_city']?.toString() ?? '';
        regNumberController.text =
            data['registration_number']?.toString() ?? '';
        descController.text = data['description']?.toString() ?? '';

        // features (columns)
        for (var label in featureMap.keys) {
          final col = featureMap[label]!;
          final val = data[col];
          selectedFeatures[label] = (val == null)
              ? 0
              : (int.tryParse(val.toString()) ?? 0);
        }

        // safe images parsing → filter invalid, convert maps, sort primary first
        List<Map<String, dynamic>> imgs = [];
        try {
          final rawImages = data['images'];
          if (rawImages is List) {
            imgs = rawImages
                .where((e) => e is Map)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
            imgs.sort((a, b) {
              final ai = int.tryParse(a['is_primary']?.toString() ?? '0') ?? 0;
              final bi = int.tryParse(b['is_primary']?.toString() ?? '0') ?? 0;
              return bi.compareTo(ai);
            });
          }
        } catch (e) {
          debugPrint('image parse error: $e');
          imgs = [];
        }
        images = imgs;

        setState(() {
          car = data;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to fetch car details")),
        );
      }
    } catch (e) {
      debugPrint("fetchCarDetails error: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> pickImages() async {
    if (editingLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Image editing disabled — edit limit reached"),
        ),
      );
      return;
    }

    try {
      final List<XFile>? picked = await _picker.pickMultiImage(
        imageQuality: 80,
      );
      if (picked != null && picked.isNotEmpty) {
        setState(() {
          _pickedFiles.addAll(picked.map((e) => File(e.path)));
        });
      }
    } catch (e) {
      debugPrint("pickImages: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Image pick error: $e")));
    }
  }

  Future<void> uploadPickedImages({int? primaryIndexAmongPicked}) async {
    if (editingLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Image editing disabled — edit limit reached"),
        ),
      );
      return;
    }
    if (_pickedFiles.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No images selected")));
      return;
    }

    setState(() => uploadingImages = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token") ?? "";

    if (token.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Login required")));
      setState(() => uploadingImages = false);
      return;
    }

    try {
      for (int i = 0; i < _pickedFiles.length; i++) {
        final file = _pickedFiles[i];
        final isPrimary = (i == primaryIndexAmongPicked) ? "1" : "0";

        final request = http.MultipartRequest(
          "POST",
          Uri.parse("$baseUrl/car-images/${widget.carId}"),
        );

        request.headers["Authorization"] = "Bearer $token";
        request.headers["Accept"] = "application/json";

        // ---- THE ONLY CORRECT FIELD NAME ----
        request.files.add(
          await http.MultipartFile.fromPath(
            "images[]", // 👈 Laravel requires this
            file.path,
            contentType: MediaType(
              "image",
              file.path.endsWith(".png") ? "png" : "jpeg",
            ),
          ),
        );

        // Backend accepts this flag
        request.fields["is_primary"] = isPrimary;

        final response = await request.send();

        final body = await response.stream.bytesToString();
        debugPrint("UPLOAD RESPONSE: ${response.statusCode} → $body");

        if (response.statusCode != 200 && response.statusCode != 201) {
          debugPrint("Upload failed");
        }
      }

      _pickedFiles.clear();
      await fetchCarDetails();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Images uploaded successfully")),
      );
    } catch (e) {
      debugPrint("Upload error: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Upload error: $e")));
    } finally {
      setState(() => uploadingImages = false);
    }
  }

  Future<void> deleteImage(int imageId) async {
    if (editingLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Cannot delete images — edit limit reached"),
        ),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    if (token.isEmpty) return;

    try {
      final resp = await http.delete(
        Uri.parse('$baseUrl/car-images/$imageId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (resp.statusCode == 200 || resp.statusCode == 204) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Image deleted")));
        await fetchCarDetails();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Delete failed: ${resp.statusCode}")),
        );
      }
    } catch (e) {
      debugPrint("deleteImage error: $e");
    }
  }

  Future<void> setPrimaryImage(int imageId) async {
    if (editingLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Cannot modify images — edit limit reached"),
        ),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    if (token.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Login required")));
      return;
    }

    setState(() => saving = true);

    try {
      final url = Uri.parse(
        '$baseUrl/car-listings/${widget.carId}/images/$imageId/set-primary',
      );

      debugPrint("PRIMARY URL (POST): $url");

      final resp = await http.post(
        url,
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      debugPrint("PRIMARY RESPONSE: ${resp.statusCode} → ${resp.body}");

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Primary image updated successfully")),
        );

        await fetchCarDetails(); // Refresh to reorder images
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed: ${resp.statusCode}")));
      }
    } catch (e) {
      debugPrint("setPrimaryImage error: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> saveAllChanges() async {
    // Prevent saving when locked
    if (editingLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "You have reached the maximum allowed edits for this listing.",
          ),
        ),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    if (token.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Login required")));
      return;
    }

    setState(() => saving = true);

    try {
      final Map<String, dynamic> payload = {
        "title": titleController.text.trim(),
        "make": makeController.text.trim(),
        "model": modelController.text.trim(),
        "variant": variantController.text.trim(),
        "year": int.tryParse(yearController.text.trim()),
        "km_driven": int.tryParse(kmController.text.trim()),
        "fuel_type": fuelController.text.trim(),
        "transmission": transmissionController.text.trim(),
        "color": colorController.text.trim(),
        "price": priceController.text.trim().isEmpty
            ? car!["price"]
            : int.tryParse(
                    priceController.text
                        .trim()
                        .replaceAll(",", "")
                        .replaceAll(".00", ""),
                  ) ??
                  car!["price"],

        "registration_state": regStateController.text.trim(),
        "registration_city": regCityController.text.trim(),
        "registration_number": regNumberController.text.trim(),
        "description": descController.text.trim(),
        "accident": car?["accident"],
      };

      selectedFeatures.forEach((label, value) {
        final col = featureMap[label]!;
        payload[col] = value;
      });

      final resp = await http.put(
        Uri.parse('$baseUrl/car-listings/${widget.carId}'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      );

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        // ---- NEW: increment local edit count and show messages ----
        await _incrementEditCountAndMaybeLock();

        if (editCount == 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Changes saved. You can edit this listing only one time more.",
              ),
            ),
          );
        } else if (editCount >= 2) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Maximum edit limit reached. You cannot edit this listing anymore.",
              ),
            ),
          );
        } else {
          // fallback: original message
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text("Listing updated")));
        }

        await fetchCarDetails();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Save failed: ${resp.statusCode}")),
        );
      }
    } catch (e) {
      debugPrint("saveAllChanges error: $e");
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void _confirmDeleteImage(int imageId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Image"),
        content: const Text("Are you sure?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              deleteImage(imageId);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _confirmSetPrimary(int imageId) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Set Primary"),
        content: const Text("Make this the main image?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setPrimaryImage(imageId);
            },
            child: const Text("Set", style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );
  }

  // End of Part 1
  // Part 2 of 3 — build() and top UI sections

  // ------------------- NEW UI IMPLEMENTATION -------------------

  @override
  Widget build(BuildContext context) {
    final Color bgBeige = const Color(0xFFEDE8D0);
    final Color accent = Colors.brown.shade700;

    return Scaffold(
      backgroundColor: bgBeige,
      appBar: AppBar(
        backgroundColor: bgBeige,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: BackButton(color: Colors.brown.shade900),
        title: Text(
          "Edit Car Details",
          style: TextStyle(
            color: Colors.brown.shade900,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: loading
          ? Center(child: CircularProgressIndicator(color: accent))
          : car == null
          ? const Center(child: Text("Car details not found"))
          : SingleChildScrollView(
              // No ConstrainedBox here! This allows standard scrolling.
              padding: const EdgeInsets.only(bottom: 40),
              child: Column(
                children: [
                  _buildImageSection(accent),
                  _buildBasicInfoSection(accent),
                  _buildRegistrationSection(accent),
                  _buildPriceDescSection(accent),
                  _buildFeatureSection(accent),
                  const SizedBox(height: 20),
                  _buildActionButtons(accent),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required Color accent,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 4, height: 18, color: accent),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.brown.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    bool isNumber = false,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: !editingLocked, // <-- NEW: disable when edits exhausted
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        maxLines: lines,
        minLines: lines > 1 ? 2 : 1,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Colors.grey.shade600),
          filled: true,
          fillColor: Colors.grey.shade50,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Colors.brown, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildImageSection(Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(width: 4, height: 20, color: accent),
              const SizedBox(width: 8),
              Text(
                "Images",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.brown[900],
                ),
              ),
            ],
          ),
        ),

        // --------------------- EXISTING IMAGES ----------------------
        if (images.isNotEmpty)
          SizedBox(
            height: 180,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, index) {
                final img = images[index];
                final imageUrl =
                    "https://mobileapp.moryacars.in/storage/${img['image_path']}";
                final bool isPrimary =
                    (int.tryParse(img["is_primary"].toString()) ?? 0) == 1;

                return Container(
                  width: 240,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade200,
                  ),
                  child: Stack(
                    children: [
                      // IMAGE
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imageUrl,
                          width: 240,
                          height: 180,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            alignment: Alignment.center,
                            color: Colors.grey.shade300,
                            child: const Icon(Icons.broken_image, size: 40),
                          ),
                        ),
                      ),

                      // PRIMARY BADGE
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isPrimary ? Colors.green : Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isPrimary ? "PRIMARY" : "IMAGE",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      // ACTION BUTTONS
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Row(
                          children: [
                            // SET PRIMARY
                            if (!isPrimary)
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: Colors.white,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.star,
                                    size: 18,
                                    color: Colors.orange,
                                  ),
                                  onPressed: () =>
                                      _confirmSetPrimary(img["id"]),
                                ),
                              ),
                            const SizedBox(width: 6),

                            // DELETE IMAGE
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.white,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  size: 18,
                                  color: Colors.red,
                                ),
                                onPressed: () => _confirmDeleteImage(img["id"]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          )
        else
          Container(
            height: 130,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Text(
                "No images uploaded",
                style: TextStyle(fontSize: 14, color: Colors.black54),
              ),
            ),
          ),

        const SizedBox(height: 14),

        // --------------------- PICKED IMAGES PREVIEW ----------------------
        if (_pickedFiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(_pickedFiles.length, (index) {
                final file = _pickedFiles[index];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        file,
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _pickedFiles.removeAt(index));
                        },
                        child: const CircleAvatar(
                          radius: 10,
                          backgroundColor: Colors.red,
                          child: Icon(
                            Icons.close,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),

        const SizedBox(height: 14),

        // --------------------- BUTTONS ----------------------
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              // SELECT IMAGES BUTTON
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: editingLocked ? null : pickImages,
                  icon: const Icon(Icons.add_a_photo, size: 18),
                  label: const Text("Select Images"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accent,
                    side: BorderSide(color: accent, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // UPLOAD BUTTON
              if (_pickedFiles.isNotEmpty)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (uploadingImages || editingLocked)
                        ? null
                        : () => uploadPickedImages(),

                    icon: uploadingImages
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.cloud_upload, size: 18),
                    label: const Text("Upload"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),
      ],
    );
  }

  // End of Part 2
  // Part 3 of 3 — remaining widgets and end of class

  Widget _buildBasicInfoSection(Color accent) {
    return _buildSectionCard(
      title: "Vehicle Details",
      accent: accent,
      children: [
        Row(
          children: [
            Expanded(child: _buildTextField(makeController, "Make")),
            const SizedBox(width: 10),
            Expanded(child: _buildTextField(modelController, "Model")),
          ],
        ),
        Row(
          children: [
            Expanded(child: _buildTextField(variantController, "Insurance")),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: (car?['accident'] ?? 'no').toString().toLowerCase(),
                items: const [
                  DropdownMenuItem(value: 'no', child: Text("No Accident")),
                  DropdownMenuItem(
                    value: 'minor',
                    child: Text("Minor Accident"),
                  ),
                  DropdownMenuItem(
                    value: 'major',
                    child: Text("Major Accident"),
                  ),
                ],
                onChanged: editingLocked
                    ? null
                    : (value) {
                        setState(() {
                          car?['accident'] = value;
                        });
                      },

                decoration: InputDecoration(
                  labelText: "Accident",
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  labelStyle: TextStyle(color: Colors.grey.shade600),
                ),

                icon: Icon(
                  Icons.arrow_drop_down,
                  color: editingLocked ? Colors.grey : Colors.brown,
                ),

                style: const TextStyle(fontSize: 15, color: Colors.black),
              ),
            ),

            //Do changes here later for accidental non accidental
          ],
        ),

        Row(
          children: [
            Expanded(
              child: _buildTextField(yearController, "Year", isNumber: true),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildTextField(kmController, "KM Driven", isNumber: true),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _buildTextField(fuelController, "Fuel Type")),
            const SizedBox(width: 10),
            Expanded(
              child: _buildTextField(transmissionController, "Transmission"),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _buildTextField(titleController, "Car Title")),
          ],
        ),
      ],
    );
  }

  Widget _buildRegistrationSection(Color accent) {
    return _buildSectionCard(
      title: "Registration Info",
      accent: accent,
      children: [
        Row(
          children: [
            Expanded(child: _buildTextField(regStateController, "State")),
            const SizedBox(width: 10),
            Expanded(child: _buildTextField(regCityController, "City")),
          ],
        ),
        _buildTextField(regNumberController, "Registration Number"),
      ],
    );
  }

  Widget _buildPriceDescSection(Color accent) {
    return _buildSectionCard(
      title: "Price & Description",
      accent: accent,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                priceController,
                "Price (INR)",
                isNumber: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: _buildTextField(colorController, "Color")),
          ],
        ),
        _buildTextField(descController, "Description", lines: 3),
      ],
    );
  }

  Widget _buildFeatureSection(Color accent) {
    return _buildSectionCard(
      title: "Features",
      accent: accent,
      children: [
        Wrap(
          spacing: 0,
          children: featureMap.keys.map((label) {
            return SizedBox(
              width: MediaQuery.of(context).size.width / 2 - 40,
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                activeColor: accent,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(label, style: const TextStyle(fontSize: 14)),
                value: selectedFeatures[label] == 1,
                onChanged: editingLocked
                    ? null
                    : (val) {
                        setState(
                          () => selectedFeatures[label] = (val == true) ? 1 : 0,
                        );
                      },
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      width: double.infinity,
      child: ElevatedButton(
        onPressed: (saving || editingLocked) ? null : saveAllChanges,
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: saving
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Text(
                "SAVE CHANGES",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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

// End of Part 3 — full file complete
