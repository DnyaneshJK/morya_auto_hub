import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../theme/app_theme.dart';
import 'CitySelectionPage.dart';

class FiltersPage extends StatefulWidget {
  final Map<String, dynamic>? previousFilters;
  final String? previousSort;

  const FiltersPage({super.key, this.previousFilters, this.previousSort});

  @override
  State<FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<FiltersPage> {
  final String baseUrl = "https://mobileapp.moryacars.in/api/v1";

  // Selected values
  String? selectedBrand;
  String? selectedBrandId;
  String? selectedModel;
  String? selectedYear;
  String? selectedKm;
  String? selectedFuel;
  String? selectedTransmission;
  String? selectedBodyType;
  int? selectedOwnerCount;
  String? selectedCity;
  String? selectedSortKey;

  // API data lists
  List<dynamic> brands = []; // full objects {id,name}
  List<dynamic> models = [];
  List<String> years = [];
  List<String> kmOptions = [];
  List<String> fuelTypes = [];
  List<String> transmissions = [];
  List<String> bodyTypes = [];
  List<int> ownerCounts = [];
  List<String> cities = [];
  List<Map<String, dynamic>> sortOptions = [];

  @override
  void initState() {
    super.initState();
    loadBaseFilters();
    loadSortOptions();
    loadMakes();
  }

  // Load static filters (years, km, fuel…)
  Future<void> loadBaseFilters() async {
    try {
      final res = await http.get(Uri.parse("$baseUrl/filters"));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        years = List<String>.from(data["years"].map((e) => e.toString()));
        kmOptions = List<String>.from(data["km_options"]);
        fuelTypes = List<String>.from(data["fuel_types"]);
        transmissions = List<String>.from(data["transmissions"]);
        bodyTypes = List<String>.from(data["body_types"]);
        ownerCounts = List<int>.from(data["owner_counts"]);
        cities = List<String>.from(data["cities"]);

        setState(() {});
      }
    } catch (_) {}
  }

  // Load brands from /car-makes
  Future<void> loadMakes() async {
    try {
      final res = await http.get(Uri.parse("$baseUrl/car-makes"));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        brands = decoded["data"];

        restorePreviousSelections(); // important: after brands load

        setState(() {});
      }
    } catch (_) {}
  }

  // Load models for a brand
  Future<void> loadModels(String makeId) async {
    models.clear();
    setState(() {});

    try {
      final res = await http.get(
        Uri.parse("$baseUrl/car-models?make_id=$makeId"),
      );
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        models = decoded["data"];
        setState(() {});
      }
    } catch (_) {}
  }

  // Load sort options from API: /sort-options
  Future<void> loadSortOptions() async {
    try {
      final res = await http.get(Uri.parse("$baseUrl/sort-options"));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body);
        // API returns a list of objects: [{ "key": "...", "label": "..." }, ...]
        setState(() {
          sortOptions = List<Map<String, dynamic>>.from(list);
        });
      } else {
        // fallback: empty
        setState(() => sortOptions = []);
      }
    } catch (e) {
      debugPrint("loadSortOptions error: $e");
      setState(() => sortOptions = []);
    }
  }

  // Restore previously selected values
  void restorePreviousSelections() {
    if (widget.previousFilters == null) return;

    final f = widget.previousFilters!;

    selectedBrand = f["make"];
    selectedModel = f["model"];
    selectedYear = f["year"];
    selectedKm = f["km"];
    selectedFuel = f["fuel"];
    selectedTransmission = f["transmission"];
    selectedBodyType = f["body_type"];
    selectedOwnerCount = f["owner_count"];
    selectedCity = f["city"];
    selectedSortKey = widget.previousSort;

    // find brand_id for the selected brand
    if (selectedBrand != null) {
      final match = brands.firstWhere(
        (b) => b["name"] == selectedBrand,
        orElse: () => null,
      );
      if (match != null) {
        selectedBrandId = match["id"].toString();
        loadModels(selectedBrandId!);
      }
    }
  }

  Widget dropdown({
    required String label,
    required dynamic value,
    required List items,
    required Function(dynamic) onChanged,
    bool isModel = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF5A4632),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.black12),
          ),
          child: DropdownButton(
            isExpanded: true,
            underline: const SizedBox(),
            value: value,
            hint: const Text("Select"),
            items: items.map((e) {
              String text = isModel ? e["name"] : e.toString();
              return DropdownMenuItem(
                value: isModel ? e["name"] : e,
                child: Text(text),
              );
            }).toList(),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "Filters",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // BRAND
            dropdown(
              label: "Brand",
              value: selectedBrand,
              items: brands.map((e) => e["name"]).toList(),
              onChanged: (v) {
                selectedBrand = v;
                selectedModel = null;

                final match = brands.firstWhere((b) => b["name"] == v);

                selectedBrandId = match["id"].toString();
                loadModels(selectedBrandId!);

                setState(() {});
              },
            ),

            // MODEL
            dropdown(
              label: "Model",
              value: selectedModel,
              items: models,
              isModel: true,
              onChanged: (v) => setState(() => selectedModel = v),
            ),

            // YEAR
            dropdown(
              label: "Year",
              value: selectedYear,
              items: years,
              onChanged: (v) => setState(() => selectedYear = v),
            ),

            dropdown(
              label: "Kilometers",
              value: selectedKm,
              items: kmOptions,
              onChanged: (v) => setState(() => selectedKm = v),
            ),

            dropdown(
              label: "Fuel",
              value: selectedFuel,
              items: fuelTypes,
              onChanged: (v) => setState(() => selectedFuel = v),
            ),

            dropdown(
              label: "Transmission",
              value: selectedTransmission,
              items: transmissions,
              onChanged: (v) => setState(() => selectedTransmission = v),
            ),

            dropdown(
              label: "Body Type",
              value: selectedBodyType,
              items: bodyTypes,
              onChanged: (v) => setState(() => selectedBodyType = v),
            ),

            dropdown(
              label: "Owner Count",
              value: selectedOwnerCount,
              items: ownerCounts,
              onChanged: (v) => setState(() => selectedOwnerCount = v),
            ),

            // CITY selector
            InkWell(
              onTap: () async {
                final city = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CitySelectionPage()),
                );
                if (city != null) setState(() => selectedCity = city);
              },
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.black12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selectedCity ?? "Select City",
                        style: TextStyle(
                          color: selectedCity == null
                              ? Colors.black45
                              : Colors.black,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            // APPLY
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context, {
                    "make": selectedBrand,
                    "model": selectedModel,
                    "year": selectedYear,
                    "km": selectedKm,
                    "fuel_type": selectedFuel,
                    "transmission": selectedTransmission,
                    "body_type": selectedBodyType,
                    "owner_count": selectedOwnerCount,
                    "city": selectedCity,
                    "sort": selectedSortKey,
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                ),
                child: const Text(
                  "Apply Filters",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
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
