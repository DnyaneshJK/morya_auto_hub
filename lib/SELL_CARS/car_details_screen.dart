import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:morya_cars/SELL_CARS/CitySelectionPage.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:morya_cars/SELL_CARS/car_features_upload.dart';
import 'package:morya_cars/SELL_CARS/add_images_upload.dart';
import 'package:morya_cars/SELL_CARS/sell_timing_screen.dart';
import 'package:morya_cars/theme/app_theme.dart';

class CarDetailsScreen extends StatefulWidget {
  final String carNumber;
  final String carBrand;
  final String? carLogo;

  const CarDetailsScreen({
    super.key,
    required this.carNumber,
    required this.carBrand,
    this.carLogo,
  });

  @override
  State<CarDetailsScreen> createState() => _CarDetailsScreenState();
}

class _CarDetailsScreenState extends State<CarDetailsScreen> {
  final _modelController = TextEditingController();
  final _locationController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _colorController = TextEditingController();

  String? _detectedState;
  double? _latitude;
  double? _longitude;

  // Error flags for red highlighting
  bool _errorFuel = false;
  bool _errorTrans = false;
  bool _errorYear = false;
  bool _errorModel = false;
  bool _errorBodyType = false;
  bool _errorColor = false;
  bool _errorKm = false;
  bool _errorInsurance = false;
  bool _errorOwnership = false;
  bool _errorAccident = false;
  bool _errorLocation = false;

  // Make/Model API variables
  int? _makeId;
  List<Map<String, dynamic>> _makes = [];
  List<Map<String, dynamic>> _models = [];
  List<String> _modelNames = [];
  bool _modelsAvailable = false;
  bool _isLoadingMakes = false;
  bool _isLoadingModels = false;

  String? _selectedModel;
  String? _selectedFuelType;
  String? _selectedTransmissionType;
  String? _selectedYear;
  String? _selectedBodyType;
  int? _selectedKm;
  String? _selectedInsurance;
  String? _selectedOwnership;
  String? _selectedAccident;

  final List<String> _fuelOptions = ['Petrol', 'Diesel', 'CNG', 'Electric'];
  final List<String> _transmissionOptions = ['Manual', 'Automatic'];
  final List<String> _bodyTypes = [
    'Sedan',
    'Hatchback',
    'SUV',
    'MUV',
    'Coupe',
    'Convertible',
    'Pickup',
    'Luxury',
  ];

  final List<String> _yearOptions = List<String>.generate(
    30,
    (i) => (DateTime.now().year - i).toString(),
  );

  final List<int> _kmOptions = [
    10000,
    20000,
    40000,
    60000,
    80000,
    100000,
    120000,
  ];

  final List<String> _insuranceOptions = [
    'Comprehensive',
    'Third Party',
    'Zero Depreciation',
    'None',
  ];

  final List<String> _ownershipOptions = [
    '1st Owner',
    '2nd Owner',
    '3rd Owner',
    '4th+ Owner',
  ];

  final List<String> _accidentOptions = [
    "No Accident",
    "Minor Accident",
    "Major Accident",
  ];

  bool _isSubmitting = false;
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  final Color bgBeige = const Color(0xFFF5F5DC);
  final Color accent = const Color(0xFFB8860B);

  @override
  void initState() {
    super.initState();
    _fetchMakesAndModels();
    _getUserLocation();
  }

  @override
  void dispose() {
    _modelController.dispose();
    _locationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ======================
  // SCROLL TO FIELD
  // ======================
  void _scrollTo(double offset) {
    _scrollController.animateTo(
      offset,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  // ======================
  // VALIDATION
  // ======================
  bool _validateForm() {
    bool error = false;

    setState(() {
      _errorFuel = _selectedFuelType == null;
      _errorTrans = _selectedTransmissionType == null;
      _errorYear = _selectedYear == null;
      _errorModel =
          (!_modelsAvailable && _modelController.text.isEmpty) ||
          (_modelsAvailable && _selectedModel == null);
      _errorBodyType = _selectedBodyType == null;
      _errorColor = _colorController.text.trim().isEmpty;
      _errorKm = _selectedKm == null;
      _errorInsurance = _selectedInsurance == null;
      _errorOwnership = _selectedOwnership == null;
      _errorAccident = _selectedAccident == null;
      _errorLocation = _locationController.text.trim().isEmpty;

      if (_errorFuel ||
          _errorTrans ||
          _errorYear ||
          _errorModel ||
          _errorBodyType ||
          _errorColor ||
          _errorKm ||
          _errorInsurance ||
          _errorOwnership ||
          _errorAccident ||
          _errorLocation) {
        error = true;
      }
    });

    // Auto-scroll to first error
    if (_errorFuel)
      _scrollTo(0);
    else if (_errorTrans)
      _scrollTo(100);
    else if (_errorYear)
      _scrollTo(150);
    else if (_errorModel)
      _scrollTo(250);
    else if (_errorBodyType)
      _scrollTo(350);
    else if (_errorColor)
      _scrollTo(400);
    else if (_errorKm)
      _scrollTo(500);
    else if (_errorInsurance)
      _scrollTo(550);
    else if (_errorOwnership)
      _scrollTo(650);
    else if (_errorAccident)
      _scrollTo(750);
    else if (_errorLocation)
      _scrollTo(850);

    return !error;
  }

  // ======================
  // GET LOCATION
  // ======================
  Future<void> _getUserLocation() async {
    try {
      LocationPermission permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever)
        return;

      Position pos = await Geolocator.getCurrentPosition();
      _latitude = pos.latitude;
      _longitude = pos.longitude;

      // Get state only — DO NOT auto-fill user's city
      final placemarks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );

      if (placemarks.isNotEmpty) {
        _detectedState = placemarks.first.administrativeArea; // OPTIONAL
      }

      setState(() {});
    } catch (_) {}
  }

  // ======================
  // API: FETCH MAKES & MODELS
  // ======================

  String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), "");

  Future<void> _fetchMakesAndModels() async {
    setState(() => _isLoadingMakes = true);
    try {
      final resp = await http.get(
        Uri.parse('$baseUrl/car-makes'),
        headers: {"Accept": "application/json"},
      );

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final List raw = decoded is Map ? decoded['data'] : decoded;

        _makes = List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e)),
        );

        final target = _normalize(widget.carBrand);
        Map<String, dynamic>? match;

        for (var m in _makes) {
          final name = (m['name'] ?? m['make_name'] ?? "").toString();
          final norm = _normalize(name);
          if (norm.contains(target) || target.contains(norm)) {
            match = m;
            break;
          }
        }

        if (match != null) {
          _makeId = match['id'];
          await _fetchModels(_makeId!);
        } else {
          _modelsAvailable = false;
        }
      }
    } catch (_) {}
    setState(() => _isLoadingMakes = false);
  }

  Future<void> _fetchModels(int makeId) async {
    setState(() => _isLoadingModels = true);

    try {
      final resp = await http.get(
        Uri.parse('$baseUrl/car-models?make_id=$makeId'),
        headers: {"Accept": "application/json"},
      );

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final raw = decoded is Map ? decoded['data'] : decoded;

        _models = List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e)),
        );

        _modelNames = _models
            .map((m) => m['name'] ?? m['model_name'] ?? m['model'] ?? "")
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();

        _modelsAvailable = _modelNames.isNotEmpty;
      }
    } catch (_) {}

    setState(() => _isLoadingModels = false);
  }

  String mapAccidentToBackend(String? value) {
    if (value == null) return "";

    switch (value) {
      case "No Accident":
        return "no";
      case "Minor Accident":
        return "minor";
      case "Major Accident":
        return "major";
      default:
        return value.toLowerCase();
    }
  }

  // ======================
  // CREATE LISTING
  // ======================
  Future<void> _createListingAndProceed() async {
    _clearErrors();

    bool hasError = false;

    // ===== VALIDATIONS (in order) =====

    // 1. Fuel Type
    if (_selectedFuelType == null) {
      _errorFuel = true;
      hasError = true;
      _scrollTo(0);
    }

    // 2. Transmission
    if (_selectedTransmissionType == null) {
      _errorTrans = true;
      hasError = true;
      _scrollTo(100);
    }

    // 3. Year
    if (_selectedYear == null) {
      _errorYear = true;
      hasError = true;
      _scrollTo(180);
    }

    // 4. Model
    final modelValue = _modelsAvailable
        ? _selectedModel
        : _modelController.text.trim();

    if (modelValue == null || modelValue.isEmpty) {
      _errorModel = true;
      hasError = true;
      _scrollTo(260);
    }

    // 5. Body Type
    if (_selectedBodyType == null) {
      _errorBodyType = true;
      hasError = true;
      _scrollTo(340);
    }

    // 6. Color
    if (_colorController.text.trim().isEmpty) {
      _errorColor = true;
      hasError = true;
      _scrollTo(420);
    }

    // 7. KM Driven
    if (_selectedKm == null) {
      _errorKm = true;
      hasError = true;
      _scrollTo(500);
    }

    // 8. Insurance
    if (_selectedInsurance == null) {
      _errorInsurance = true;
      hasError = true;
      _scrollTo(580);
    }

    // 9. Ownership
    if (_selectedOwnership == null) {
      _errorOwnership = true;
      hasError = true;
      _scrollTo(660);
    }

    // 10. Accident Info
    if (_selectedAccident == null) {
      _errorAccident = true;
      hasError = true;
      _scrollTo(740);
    }

    // 11. Location
    if (_locationController.text.trim().isEmpty) {
      _errorLocation = true;
      hasError = true;
      _scrollTo(820);
    }

    setState(() {}); // update UI

    if (hasError) return; // STOP → don't proceed further

    // ================
    // ALL FIELDS VALID → go ahead
    // ================

    setState(() => _isSubmitting = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final url = Uri.parse('$baseUrl/car-listings');

      final body = {
        "title": "${widget.carBrand} $modelValue",
        "make": widget.carBrand,
        "model": modelValue,
        "variant": _selectedInsurance ?? 'N/A',
        "year": _selectedYear ?? '',
        "km_driven": _selectedKm.toString(),
        "fuel_type": _selectedFuelType,
        "transmission": _selectedTransmissionType,
        "body_type": _selectedBodyType,
        "color": _colorController.text.trim(),
        "price": "0",
        "is_negotiable": "1",
        "owner_count": _selectedOwnership?.replaceAll(RegExp(r'[^0-9]'), ''),
        "registration_number": widget.carNumber,
        "registration_state": widget.carNumber.substring(0, 2).toUpperCase(),
        "accident": mapAccidentToBackend(_selectedAccident),
        "registration_city": _locationController.text.trim(),
        "location_city": _locationController.text.trim(),
        "location_state": _detectedState ?? "Unknown",
        "latitude": _latitude?.toString() ?? "",
        "longitude": _longitude?.toString() ?? "",
      };
      final accidentValue = mapAccidentToBackend(_selectedAccident);
      final resp = await http.post(
        url,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        final listingId = data['data']?['id'];

        if (listingId != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CarFeaturesUpload(
                listingId: listingId,
                baseUrl: baseUrl,
                bgBeige: bgBeige,
                accent: accent,
              ),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: ${resp.body}")));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _clearErrors() {
    setState(() {
      _errorFuel = false;
      _errorTrans = false;
      _errorYear = false;
      _errorModel = false;
      _errorBodyType = false;
      _errorColor = false;
      _errorKm = false;
      _errorInsurance = false;
      _errorOwnership = false;
      _errorAccident = false;
      _errorLocation = false;
    });
  }

  // ======================
  // ERROR-HIGHLIGHTING TEXTFIELD
  // ======================
  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    bool error = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      style: TextStyle(color: Colors.brown[900]),

      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: error ? Colors.red : Colors.brown[700],
          fontSize: 16,
        ),
        filled: true,
        fillColor: Colors.brown[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: error ? Colors.red : Colors.grey.shade400,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: error ? Colors.red : accent, width: 2),
        ),
      ),
    ),
  );
  // ======================
  // DROPDOWN WITH ERROR STATE
  // ======================
  Widget _buildDropdownField<T>(
    String label,
    List<T> items,
    T? value,
    ValueChanged<T?> onChanged, {
    bool error = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<T>(
      value: value,
      onChanged: onChanged,
      items: items
          .map((v) => DropdownMenuItem(value: v, child: Text(v.toString())))
          .toList(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: error ? Colors.red : Colors.brown[700]),
        filled: true,
        fillColor: Colors.brown[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: error ? Colors.red : Colors.grey.shade400,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: error ? Colors.red : accent, width: 2),
        ),
      ),
      icon: Icon(Icons.arrow_drop_down, color: error ? Colors.red : accent),
    ),
  );

  // ======================
  // CHOICE CHIPS WITH ERROR HIGHLIGHT
  // ======================
  Widget _buildChoiceChipRow(
    String label,
    List<String> options,
    String? selected,
    ValueChanged<String> onSelected, {
    bool error = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: error ? Colors.red : Colors.brown[900],
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((option) {
          final isSelected = selected == option;
          return ChoiceChip(
            label: Text(option),
            selected: isSelected,
            onSelected: (_) => onSelected(option),
            backgroundColor: Colors.brown[100],
            selectedColor: accent,
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : Colors.brown[900],
            ),
            side: BorderSide(
              color: error ? Colors.red : Colors.transparent,
              width: error ? 1.5 : 0,
            ),
          );
        }).toList(),
      ),
    ],
  );

  // ======================
  // MAIN UI BUILD
  // ======================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgBeige,
      appBar: AppBar(
        title: const Text("Your Car Details"),
        backgroundColor: accent,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController, // attach scroll controller
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // TITLE
              Center(
                child: Text(
                  widget.carBrand,
                  style: TextStyle(
                    color: accent,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // -------------------------
              // FUEL TYPE
              // -------------------------
              _buildChoiceChipRow(
                "Select Fuel Type",
                _fuelOptions,
                _selectedFuelType,
                (v) => setState(() => _selectedFuelType = v),
                error: _errorFuel,
              ),

              const SizedBox(height: 12),

              // -------------------------
              // TRANSMISSION
              // -------------------------
              _buildChoiceChipRow(
                "Select Transmission",
                _transmissionOptions,
                _selectedTransmissionType,
                (v) => setState(() => _selectedTransmissionType = v),
                error: _errorTrans,
              ),

              const SizedBox(height: 12),

              // -------------------------
              // YEAR
              // -------------------------
              _buildDropdownField(
                "Select Manufacturing Year",
                _yearOptions,
                _selectedYear,
                (v) => setState(() => _selectedYear = v),
                error: _errorYear,
              ),

              // -------------------------
              // MODEL (Dynamic OR Manual)
              // -------------------------
              if (_isLoadingMakes || _isLoadingModels)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: const [
                      CircularProgressIndicator(strokeWidth: 2),
                      SizedBox(width: 10),
                      Text("Loading models..."),
                    ],
                  ),
                )
              else if (_modelsAvailable)
                _buildDropdownField(
                  "Select Model",
                  _modelNames,
                  _selectedModel,
                  (v) {
                    setState(() {
                      _selectedModel = v;
                      _modelController.text = v ?? "";
                    });
                  },
                  error: _errorModel,
                )
              else
                _buildTextField(
                  _modelController,
                  "Enter Car Model",
                  error: _errorModel,
                ),

              // -------------------------
              // BODY TYPE
              // -------------------------
              _buildDropdownField(
                "Select Body Type",
                _bodyTypes,
                _selectedBodyType,
                (v) => setState(() => _selectedBodyType = v),
                error: _errorBodyType,
              ),

              // -------------------------
              // COLOR
              // -------------------------
              _buildTextField(
                _colorController,
                "Car Color",
                error: _errorColor,
              ),

              // -------------------------
              // KM DRIVEN
              // -------------------------
              _buildDropdownField(
                "KM Driven",
                _kmOptions,
                _selectedKm,
                (v) => setState(() => _selectedKm = v),
                error: _errorKm,
              ),

              // -------------------------
              // INSURANCE
              // -------------------------
              _buildDropdownField(
                "Insurance",
                _insuranceOptions,
                _selectedInsurance,
                (v) => setState(() => _selectedInsurance = v),
                error: _errorInsurance,
              ),

              // -------------------------
              // OWNERSHIP
              // -------------------------
              _buildDropdownField(
                "Ownership",
                _ownershipOptions,
                _selectedOwnership,
                (v) => setState(() => _selectedOwnership = v),
                error: _errorOwnership,
              ),

              // -------------------------
              // ACCIDENT
              // -------------------------
              _buildDropdownField(
                "Accident Info",
                _accidentOptions,
                _selectedAccident,
                (v) => setState(() => _selectedAccident = v),
                error: _errorAccident,
              ),

              // -------------------------
              // LOCATION
              // -------------------------
              GestureDetector(
                onTap: () async {
                  final selectedCity = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CitySelectionPage()),
                  );

                  if (selectedCity != null) {
                    setState(() {
                      _locationController.text =
                          selectedCity; // manually chosen
                    });
                  }
                },
                child: AbsorbPointer(
                  child: _buildTextField(
                    _locationController,
                    "District of Car Availability",
                    error: _errorLocation,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // -------------------------
              // SUBMIT BUTTON
              // -------------------------
              Center(
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _createListingAndProceed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 14,
                    ),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          "Create Listing & Add Features",
                          style: TextStyle(fontSize: 16),
                        ),
                ),
              ),

              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }
}
