// This is the single, central definition for your CarDetails class.
class CarDetails {
  final String brand;
  final String carNumber;
  final String model;
  final String year;
  final String transmission;
  final String fuelType;
  final String kmDriven;
  final String logoPath;
  final List<String> filePaths;
  final String sellTiming;
  final String? insuranceInfo;
  final String? ownershipInfo;
  final String? accidentHistory;
  final String? location;
  final String price;

  CarDetails({
    required this.brand,
    required this.carNumber,
    required this.model,
    required this.year,
    required this.transmission,
    required this.fuelType,
    required this.kmDriven,
    required this.logoPath,
    required this.filePaths,
    required this.sellTiming,
    this.insuranceInfo,
    this.ownershipInfo,
    this.accidentHistory,
    this.location,
    required this.price,
  });
}
