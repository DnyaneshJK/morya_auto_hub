import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:morya_cars/SELL_CARS/car_details_screen.dart';
import 'package:morya_cars/theme/app_theme.dart';

class SellCarPage extends StatefulWidget {
  const SellCarPage({super.key});

  @override
  State<SellCarPage> createState() => _SellCarPageState();
}

class CarNumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String cleaned = newValue.text.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );

    // --- ACCEPTABLE PATTERNS ---
    final modern = RegExp(r'^[A-Z]{2}\d{2}[A-Z]{2}\d{4}$'); // AA00AA0000
    final old1 = RegExp(r'^[A-Z]{2}\d{2}\d{4}$'); // AA00 0000
    final old2 = RegExp(r'^[A-Z]{2}\d{2}[A-Z]{1}\d{4}$'); // AA00A0000
    final old3 = RegExp(r'^[A-Z]{3}\d{4}$'); // AAA0000

    // Reject input longer than 10 (modern) or 7 (old3)
    if (cleaned.length > 10) {
      cleaned = cleaned.substring(0, 10);
    }

    // If cleaned text does NOT match any allowed pattern prefix → reject
    if (!_matchesAllowedPrefix(cleaned)) {
      return oldValue;
    }

    // --- FORMATTING OUTPUT ---
    String formatted = _format(cleaned);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  // Check if current input can still become a valid format
  bool _matchesAllowedPrefix(String s) {
    final patterns = [
      RegExp(r'^[A-Z]{0,2}$'), // State code typing
      RegExp(r'^[A-Z]{2}\d{0,2}$'), // AA00...
      RegExp(r'^[A-Z]{2}\d{2}[A-Z]{0,2}$'), // AA00A / AA00AA...
      RegExp(r'^[A-Z]{2}\d{2}[A-Z]{2}\d{0,4}$'), // AA00AA0000

      RegExp(r'^[A-Z]{2}\d{0,2}$'), // Old1
      RegExp(r'^[A-Z]{2}\d{2}\d{0,4}$'), // AA00 0000

      RegExp(r'^[A-Z]{2}\d{2}[A-Z]{0,1}\d{0,4}$'), // AA00A0000

      RegExp(r'^[A-Z]{0,3}$'), // AAA beginning
      RegExp(r'^[A-Z]{3}\d{0,4}$'), // AAA0000
    ];

    return patterns.any((p) => p.hasMatch(s));
  }

  // Format based on detected pattern
  String _format(String s) {
    // Modern → AA00 AA 0000
    if (RegExp(r'^[A-Z]{2}\d{2}[A-Z]{2}\d{4}$').hasMatch(s)) {
      return "${s.substring(0, 2)}${s.substring(2, 4)} "
          "${s.substring(4, 6)} ${s.substring(6)}";
    }

    // Old1 → AA 00 0000
    if (RegExp(r'^[A-Z]{2}\d{2}\d{4}$').hasMatch(s)) {
      return "${s.substring(0, 2)} ${s.substring(2, 4)} ${s.substring(4)}";
    }

    // Old2 → AA 00 A 0000
    if (RegExp(r'^[A-Z]{2}\d{2}[A-Z]{1}\d{4}$').hasMatch(s)) {
      return "${s.substring(0, 2)} ${s.substring(2, 4)} "
          "${s.substring(4, 5)} ${s.substring(5)}";
    }

    // Old3 → AAA 0000
    if (RegExp(r'^[A-Z]{3}\d{4}$').hasMatch(s)) {
      return "${s.substring(0, 3)} ${s.substring(3)}";
    }

    // Fallback → no spaces until valid
    return s;
  }
}

class _SellCarPageState extends State<SellCarPage> {
  final TextEditingController _carNumberController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  String? selectedBrand;
  String? selectedLogo;

  bool _isNavigating = false;

  final List<Map<String, String>> popularBrands = [
    {'name': 'BMW', 'logo': 'assets/logos/bmw.png'},
    {'name': 'Audi', 'logo': 'assets/logos/audi.png'},
    {'name': 'Maruti Suzuki', 'logo': 'assets/logos/maruti_suzuki.png'},
    {'name': 'Hyundai', 'logo': 'assets/logos/hundai.jpeg'},
    {'name': 'Mahindra', 'logo': 'assets/logos/mahindra.png'},
    {'name': 'Tata', 'logo': 'assets/logos/tata.png'},
    {'name': 'Honda', 'logo': 'assets/logos/honda.png'},
    {'name': 'Toyota', 'logo': 'assets/logos/toyota.png'},
    {'name': 'Ford', 'logo': 'assets/logos/ford.png'},
    {'name': 'Renault', 'logo': 'assets/logos/renault.jpg'},
    {'name': 'Volkswagen', 'logo': 'assets/logos/volkswagen.png'},
    {'name': 'Chevrolet', 'logo': 'assets/logos/chevrolet.png'},
  ];

  final List<String> otherBrands = [
    "Ashok Leyland",
    "Aston Martin",
    "BAJAJ",
    "Bentley",
    "Bugatti",
    "BYD",
    "CADILLAC",
    "CITROEN",
    "CHRYSLER",
    "Daewoo",
    "Datsun",
    "DC",
    "EICHER",
    "Ferrari",
    "Fiat",
    "Force Motors",
    "Hindustan Motors",
    "HUMMER",
    "ICML",
    "ISUZU",
    "Jaguar",
    "Jeep",
    "Kia",
    "Lamborghini",
    "Landrover",
    "Lexus",
    "Mahindra Renault",
    "Maserati",
    "Maybach",
    "Mercedes Benz",
    "MG",
    "Mini",
    "Mitsubishi",
    "Nissan",
    "Opel",
    "PMV",
    "Porsche",
    "Premier",
    "Rolls Royce",
    "ROVAR",
    "San",
    "Skoda",
    "SMPIL",
    "Ssangyong",
    "Subaru",
    "Volvo",
    "WILLYS",
  ];

  @override
  void initState() {
    super.initState();
    _carNumberController.addListener(_checkAutoNavigation);
  }

  @override
  void dispose() {
    _carNumberController.removeListener(_checkAutoNavigation);
    _carNumberController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _checkAutoNavigation() {
    if (_isNavigating) return;

    if (_carNumberController.text.isNotEmpty && selectedBrand != null) {
      _validateAndNavigate();
    }
  }

  // ✅ FINAL strict validation
  bool _isCarNumberValid(String number) {
    final regex = RegExp(
      r'^[A-Z]{2}[0-9]{2} [A-Z]{2} [0-9]{4}$',
    ); // EXCAT MH02 AB 1234
    return regex.hasMatch(number.toUpperCase());
  }

  Future<void> _validateAndNavigate() async {
    final carNumber = _carNumberController.text.trim();

    if (!_isCarNumberValid(carNumber)) {
      if (!mounted || _isNavigating) return;

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Enter a valid car number (e.g. MH02 AB 1234)"),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).clearSnackBars();

    _isNavigating = true;
    _carNumberController.removeListener(_checkAutoNavigation);

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CarDetailsScreen(
          carNumber: carNumber,
          carBrand: selectedBrand!,
          carLogo: selectedLogo,
        ),
      ),
    );

    if (mounted) {
      _isNavigating = false;
      _carNumberController.addListener(_checkAutoNavigation);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String searchText = _searchController.text.toLowerCase();

    final List<Map<String, String>> filteredPopular = popularBrands
        .where((brand) => brand['name']!.toLowerCase().contains(searchText))
        .toList();

    final List<String> filteredOther = otherBrands
        .where((brand) => brand.toLowerCase().contains(searchText))
        .toList();

    final bool isSearching = searchText.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFEDE8D0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFEDE8D0),
        elevation: 0,
        title: const Text(
          "Sell Your Car",
          style: TextStyle(
            color: Color(0xFF5A4632),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF5A4632)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 🔍 Search Bar
              TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.black),
                decoration: InputDecoration(
                  hintText: "Search for your car brand...",
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(Icons.search, color: Colors.black54),
                ),
                onChanged: (_) => setState(() {}),
              ),

              const SizedBox(height: 20),

              // 🚗 Car Number Input (STRICT format)
              TextField(
                controller: _carNumberController,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(13), // MH02 AB 1234 = 13
                  CarNumberInputFormatter(),
                ],
                textCapitalization: TextCapitalization.characters,
                keyboardType: TextInputType.visiblePassword,
                style: const TextStyle(color: Colors.black),
                decoration: InputDecoration(
                  hintText: "(e.g. MH02 AB 1234)",
                  labelText: "Enter your car number",
                  counterText: "", // hide maxLength counter
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) {
                  setState(() {});
                  _checkAutoNavigation();
                },
              ),

              const SizedBox(height: 25),

              if (!isSearching || filteredPopular.isNotEmpty)
                const Text(
                  "Popular Brands",
                  style: TextStyle(
                    color: Color(0xFF5A4632),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

              const SizedBox(height: 12),

              GridView.builder(
                itemCount: filteredPopular.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 1,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                ),
                itemBuilder: (context, index) {
                  final brand = filteredPopular[index];
                  final isSelected = selectedBrand == brand['name'];

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedBrand = brand['name'];
                        selectedLogo = brand['logo'];
                      });
                      _checkAutoNavigation();
                    },
                    child: Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? AppTheme.primaryColor
                                  : Colors.black26,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Image.asset(
                                  brand['logo']!,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                brand['name']!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF5A4632),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Positioned(
                            right: 6,
                            top: 6,
                            child: Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 25),

              const Text(
                "Other Brands",
                style: TextStyle(
                  color: Color(0xFF5A4632),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              ListView.builder(
                itemCount: filteredOther.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) {
                  final brand = filteredOther[index];
                  final bool isSelected = selectedBrand == brand;

                  return Column(
                    children: [
                      const Divider(color: Colors.black26),
                      ListTile(
                        title: Text(
                          brand,
                          style: TextStyle(
                            color: isSelected
                                ? AppTheme.primaryColor
                                : const Color(0xFF5A4632),
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            selectedBrand = brand;
                            selectedLogo = null;
                          });
                          _checkAutoNavigation();
                        },
                      ),
                      const Divider(color: Colors.black26),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
