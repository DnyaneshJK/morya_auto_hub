import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'sell_timing_screen.dart';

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
  final List<File> _selectedFiles = [];
  bool _isUploading = false;

  // ⭐ NEW: Primary image selection
  int? _primaryIndex;

  Future<void> _showMediaPicker() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.brown[50],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (c) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.camera_alt, color: widget.accent),
              title: const Text("Take Photo"),
              onTap: () async {
                Navigator.pop(context);
                final XFile? photo = await _picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 80,
                );

                if (photo != null) {
                  setState(() => _selectedFiles.add(File(photo.path)));
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: widget.accent),
              title: const Text("Choose from Gallery"),
              onTap: () async {
                Navigator.pop(context);
                final List<XFile>? images = await _picker.pickMultiImage(
                  imageQuality: 80,
                );

                if (images != null && images.isNotEmpty) {
                  setState(() {
                    _selectedFiles.addAll(images.map((e) => File(e.path)));
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _removeFile(int index) {
    setState(() {
      if (_primaryIndex == index) _primaryIndex = null;
      if (_primaryIndex != null && _primaryIndex! > index) {
        _primaryIndex = _primaryIndex! - 1;
      }
      _selectedFiles.removeAt(index);
    });
  }

  Future<void> _uploadFiles() async {
    if (_selectedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select files to upload"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_primaryIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please set a primary image"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      if (token.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Login required"),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isUploading = false);
        return;
      }

      final url = Uri.parse('${widget.baseUrl}/car-images/${widget.listingId}');
      final request = http.MultipartRequest('POST', url);

      request.headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });

      // UPLOAD IMAGES + PRIMARY FLAG
      for (int i = 0; i < _selectedFiles.length; i++) {
        final file = _selectedFiles[i];

        request.files.add(
          await http.MultipartFile.fromPath('images[]', file.path),
        );

        // send primary field
        request.fields['is_primary[]'] = (i == _primaryIndex) ? "1" : "0";
      }

      final streamedResp = await request.send();
      final respStr = await streamedResp.stream.bytesToString();

      if (streamedResp.statusCode == 200 || streamedResp.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Images Uploaded"),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SellTimingScreen(carId: widget.listingId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Upload failed: ${streamedResp.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );

        try {
          debugPrint("Response: ${jsonDecode(respStr)}");
        } catch (_) {
          debugPrint("Response text: $respStr");
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Upload error: $e"),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemWidth = MediaQuery.of(context).size.width / 3 - 16;

    return Scaffold(
      backgroundColor: widget.bgBeige,
      appBar: AppBar(
        title: const Text("Upload Photos"),
        backgroundColor: widget.accent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: _showMediaPicker,
                child: _dottedContainer(),
              ),
              const SizedBox(height: 12),

              if (_selectedFiles.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selectedFiles.asMap().entries.map((entry) {
                    final file = entry.value;
                    final index = entry.key;

                    return Stack(
                      children: [
                        Container(
                          width: itemWidth,
                          height: itemWidth,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.brown[50],
                          ),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Image.file(file, fit: BoxFit.cover),
                              ),

                              // PRIMARY BADGE
                              if (_primaryIndex == index)
                                Positioned(
                                  bottom: 6,
                                  left: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      "PRIMARY",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),

                              // SELECT AS PRIMARY BUTTON
                              Positioned(
                                bottom: 4,
                                right: 4,
                                child: InkWell(
                                  onTap: () {
                                    setState(() => _primaryIndex = index);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white70,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _primaryIndex == index
                                          ? Icons.star
                                          : Icons.star_border,
                                      color: Colors.amber,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // REMOVE IMAGE BUTTON
                        Positioned(
                          top: 0,
                          right: 0,
                          child: IconButton(
                            icon: const Icon(
                              Icons.cancel,
                              color: Colors.redAccent,
                            ),
                            onPressed: () => _removeFile(index),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),

              const SizedBox(height: 20),

              Center(
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _uploadFiles,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.accent,
                  ),
                  child: _isUploading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Upload & Continue"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dottedContainer() {
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.brown[300]!),
        borderRadius: BorderRadius.circular(10),
        color: Colors.brown[50],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_upload, color: widget.accent, size: 30),
            const SizedBox(height: 8),
            Text("Browse or Capture", style: TextStyle(color: widget.accent)),
          ],
        ),
      ),
    );
  }
}
