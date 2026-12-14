import '../models/simulation_catalog.dart';

abstract final class VehicleSearch {
  static const Set<String> workshopSynonyms = <String>{
    'auto',
    'autos',
    'fahrzeug',
    'fahrzeuge',
    'wagen',
    'garage',
    'tuning',
    'werkstatt',
    'car',
  };

  static String normalize(String query) => query
      .trim()
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('ß', 'ss')
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool isWorkshopQuery(String query) {
    final normalized = normalize(query);
    return normalized
        .split(' ')
        .any((word) => workshopSynonyms.contains(word));
  }

  static String workshopLabel(int vehicleCount) =>
      'Taktik-Werkstatt ($vehicleCount Fahrzeuge)';

  static List<CatalogVehicle> matchingVehicles(
    String query,
    List<CatalogVehicle> vehicles,
  ) {
    final normalized = normalize(query);
    if (normalized.isEmpty) return const <CatalogVehicle>[];
    if (isWorkshopQuery(normalized)) {
      return List<CatalogVehicle>.unmodifiable(vehicles);
    }

    return List<CatalogVehicle>.unmodifiable(
      vehicles.where((vehicle) {
        final words = <String>[
          vehicle.name,
          vehicle.vehicleClass.label,
          vehicle.vehicleClass.name,
          vehicle.name.split(' ').first,
        ].map(normalize);
        final searchable = words.join(' ');
        return searchable.contains(normalized);
      }),
    );
  }
}
