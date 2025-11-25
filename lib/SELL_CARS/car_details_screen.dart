import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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

  // Model dropdown variables
  int? _makeId;
  List<Map<String, dynamic>> _makes = [];
  List<Map<String, dynamic>> _models = [];
  List<String> _modelNames = [];
  String? _selectedModel;
  bool _isLoadingMakes = false;
  bool _isLoadingModels = false;
  bool _modelsAvailable = false; // if false, fallback to manual textfield

  String? _selectedFuelType;
  String? _selectedTransmissionType;
  String? _selectedYear;
  int? _selectedKm;
  String? _selectedInsurance;
  String? _selectedOwnership;
  String? _selectedAccident;

  final List<String> _fuelOptions = ['Petrol', 'Diesel', 'CNG', 'Electric'];
  final List<String> _transmissionOptions = ['Manual', 'Automatic'];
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
  final List<String> _accidentOptions = ['Non-Accidental', 'Accidental'];

  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";
  bool _isSubmitting = false;

  // Beige theme colors
  final Color bgBeige = const Color(0xFFF5F5DC);
  final Color accent = const Color(0xFFB8860B); // dark goldenrod / amber-like

  @override
  void initState() {
    super.initState();
    _fetchMakesAndModels(); // will attempt to map brand -> make_id -> models
  }

  @override
  void dispose() {
    _modelController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  /// Helper to normalize names for robust matching
  String _normalize(String input) {
    return input.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    ); // remove spaces & punctuation
  }

  Future<void> _fetchMakesAndModels() async {
    setState(() => _isLoadingMakes = true);
    try {
      final url = Uri.parse('$baseUrl/car-makes');
      final resp = await http.get(url, headers: {"Accept": "application/json"});

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);

        // backend might return { data: [...] } or [...]
        final rawList = decoded is Map && decoded['data'] != null
            ? decoded['data']
            : decoded;
        if (rawList is List) {
          _makes = List<Map<String, dynamic>>.from(
            rawList.map((e) => Map<String, dynamic>.from(e)),
          );
        } else {
          _makes = [];
        }

        // Find best matching make for widget.carBrand
        final target = _normalize(widget.carBrand);
        Map<String, dynamic>? matched;
        for (final m in _makes) {
          final name = (m['name'] ?? m['make_name'] ?? '').toString();
          if (name.isEmpty) continue;
          final norm = _normalize(name);
          if (norm == target ||
              norm.contains(target) ||
              target.contains(norm)) {
            matched = m;
            break;
          }
        }

        if (matched != null) {
          _makeId = (matched['id'] is int)
              ? matched['id']
              : int.tryParse(matched['id'].toString());
          if (_makeId != null) {
            await _fetchModels(_makeId!);
          } else {
            // No valid id — fallback to manual model input
            setState(() => _modelsAvailable = false);
          }
        } else {
          // No make matched — fallback to manual model input
          setState(() => _modelsAvailable = false);
        }
      } else {
        // error fetching makes -> fallback
        setState(() => _modelsAvailable = false);
      }
    } catch (e) {
      setState(() => _modelsAvailable = false);
    } finally {
      setState(() => _isLoadingMakes = false);
    }
  }

  Future<void> _fetchModels(int makeId) async {
    setState(() {
      _isLoadingModels = true;
      _modelsAvailable = false;
      _modelNames = [];
      _models = [];
      _selectedModel = null;
    });

    try {
      final url = Uri.parse('$baseUrl/car-models?make_id=$makeId');
      final resp = await http.get(url, headers: {"Accept": "application/json"});

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final rawList = decoded is Map && decoded['data'] != null
            ? decoded['data']
            : decoded;
        if (rawList is List && rawList.isNotEmpty) {
          _models = List<Map<String, dynamic>>.from(
            rawList.map((e) => Map<String, dynamic>.from(e)),
          );
          _modelNames = _models
              .map((m) {
                // try different common keys
                return (m['name'] ?? m['model_name'] ?? m['model'] ?? '')
                    .toString();
              })
              .where((s) => s.isNotEmpty)
              .toList();

          if (_modelNames.isNotEmpty) {
            setState(() {
              _modelsAvailable = true;
            });
          } else {
            setState(() {
              _modelsAvailable = false;
            });
          }
        } else {
          setState(() {
            _modelsAvailable = false;
          });
        }
      } else {
        setState(() {
          _modelsAvailable = false;
        });
      }
    } catch (e) {
      setState(() {
        _modelsAvailable = false;
      });
    } finally {
      setState(() => _isLoadingModels = false);
    }
  }

  Future<void> _createListingAndProceed() async {
    // validate model: if modelsAvailable, require _selectedModel; else require text in _modelController
    final modelValue = _modelsAvailable
        ? (_selectedModel ?? '')
        : _modelController.text;
    if (modelValue.isEmpty ||
        _selectedFuelType == null ||
        _selectedYear == null ||
        _selectedTransmissionType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill required fields"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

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
        setState(() => _isSubmitting = false);
        return;
      }

      final url = Uri.parse('$baseUrl/car-listings');
      final body = {
        //"user_id": prefs.getInt("user_id"),
        "title": "${widget.carBrand} $modelValue",
        "make": widget.carBrand,
        "model": modelValue,
        "variant": _selectedInsurance ?? 'N/A',
        "year": _selectedYear ?? '',
        "km_driven": _selectedKm?.toString() ?? '',
        "fuel_type": _selectedFuelType ?? '',
        "transmission": _selectedTransmissionType ?? '',
        "body_type": "Sedan",
        "color": "White",
        "price": "850000",
        "is_negotiable": "1",
        "owner_count":
            _selectedOwnership?.replaceAll(RegExp(r'[^0-9]'), '') ?? "1",
        "registration_state": "MH",
        "registration_city": _locationController.text,
        "registration_number": widget.carNumber,
      };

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
        final respJson = jsonDecode(resp.body);
        final listingId = respJson['data']?['id'];

        if (listingId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Listing created but id missing"),
              backgroundColor: Colors.orange,
            ),
          );
          setState(() => _isSubmitting = false);
          return;
        }

        // Navigate to features screen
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
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed: ${resp.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  Widget _buildTextField(TextEditingController controller, String label) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          style: TextStyle(color: Colors.brown[900]),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: Colors.brown[700]),
            filled: true,
            fillColor: Colors.brown[50],
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: accent),
            ),
          ),
        ),
      );

  Widget _buildDropdownField<T>(
    String label,
    List<T> items,
    T? value,
    ValueChanged<T?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<T>(
      value: value,
      onChanged: onChanged,
      items: items
          .map((v) => DropdownMenuItem(value: v, child: Text(v.toString())))
          .toList(),
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.brown[50],
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(Icons.arrow_drop_down, color: accent),
    ),
  );

  Widget _buildChoiceChipRow(
    String label,
    List<String> options,
    String? selectedOption,
    ValueChanged<String> onSelected,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: Colors.brown[900])),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.map((option) {
          final selected = selectedOption == option;
          return ChoiceChip(
            label: Text(option),
            selected: selected,
            onSelected: (s) => onSelected(option),
            backgroundColor: Colors.brown[100],
            selectedColor: accent,
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.brown[900],
            ),
          );
        }).toList(),
      ),
    ],
  );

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
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              _buildChoiceChipRow(
                "Select Fuel Type",
                _fuelOptions,
                _selectedFuelType,
                (value) => setState(() => _selectedFuelType = value),
              ),
              const SizedBox(height: 8),
              _buildChoiceChipRow(
                "Select Transmission",
                _transmissionOptions,
                _selectedTransmissionType,
                (value) => setState(() => _selectedTransmissionType = value),
              ),
              const SizedBox(height: 12),
              _buildDropdownField(
                "Select Year",
                _yearOptions,
                _selectedYear,
                (value) => setState(() => _selectedYear = value),
              ),

              // --- MODEL: either dropdown (if models available) or manual textfield fallback
              if (_isLoadingMakes || _isLoadingModels)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    height: 56,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.brown[50],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.brown.shade200),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 6),
                        const CircularProgressIndicator(strokeWidth: 2),
                        const SizedBox(width: 12),
                        Text(
                          "Loading models...",
                          style: TextStyle(color: Colors.brown[800]),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_modelsAvailable)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String>(
                    value: _selectedModel,
                    onChanged: (value) {
                      setState(() {
                        _selectedModel = value;
                        _modelController.text = value ?? '';
                      });
                    },
                    decoration: InputDecoration(
                      labelText: "Select Model",
                      filled: true,
                      fillColor: Colors.brown[50],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(Icons.arrow_drop_down, color: accent),
                    items: _modelNames.map((model) {
                      return DropdownMenuItem(value: model, child: Text(model));
                    }).toList(),
                  ),
                )
              else
                // fallback manual model input
                _buildTextField(_modelController, "Enter Car Model"),

              _buildDropdownField<int>(
                "KM Driven",
                _kmOptions,
                _selectedKm,
                (value) => setState(() => _selectedKm = value),
              ),
              _buildDropdownField(
                "Insurance",
                _insuranceOptions,
                _selectedInsurance,
                (v) => setState(() => _selectedInsurance = v),
              ),
              _buildDropdownField(
                "Ownership",
                _ownershipOptions,
                _selectedOwnership,
                (v) => setState(() => _selectedOwnership = v),
              ),
              _buildDropdownField(
                "Accident Info",
                _accidentOptions,
                _selectedAccident,
                (v) => setState(() => _selectedAccident = v),
              ),
              _buildTextField(_locationController, "Enter Location / City"),
              const SizedBox(height: 20),
              Center(
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _createListingAndProceed,
                  style: ElevatedButton.styleFrom(backgroundColor: accent),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("Create Listing & Add Features"),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddImagesUpload(
                          listingId: 0,
                          baseUrl: baseUrl,
                          bgBeige: bgBeige,
                          accent: accent,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    "Or skip and upload images later",
                    style: TextStyle(color: accent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
