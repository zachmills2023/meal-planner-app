import 'dart:convert';

class CountrySauce {
  const CountrySauce({
    required this.countryNumber,
    required this.country,
    required this.id,
    required this.name,
    required this.description,
  });

  final int countryNumber;
  final String country;
  final String id;
  final String name;
  final String description;
}

List<CountrySauce> parseSauceCatalog(String catalogJson) {
  final decoded = jsonDecode(catalogJson);
  if (decoded is! Map<String, dynamic> ||
      decoded['schemaVersion'] != 1 ||
      decoded['countries'] is! List) {
    throw const FormatException('The sauce catalog has an invalid structure.');
  }

  final sauces = <CountrySauce>[];
  final countryNames = <String>{};
  final sauceIds = <String>{};
  var countryNumber = 0;
  for (final countryRecord in decoded['countries'] as List) {
    if (countryRecord is! Map<String, dynamic>) {
      throw const FormatException('Sauce catalog countries must be objects.');
    }
    final number = countryRecord['number'];
    final country = countryRecord['name'];
    final sauceRecords = countryRecord['sauces'];
    if (number is! int ||
        country is! String ||
        country.isEmpty ||
        sauceRecords is! List ||
        sauceRecords.length != 3 ||
        number != countryNumber + 1 ||
        !countryNames.add(country)) {
      throw const FormatException(
        'Each numbered country must have a unique name and three sauces.',
      );
    }
    countryNumber = number;

    for (final sauceRecord in sauceRecords) {
      if (sauceRecord is! Map<String, dynamic>) {
        throw const FormatException('Sauce records must be objects.');
      }
      final id = sauceRecord['id'];
      final name = sauceRecord['name'];
      final description = sauceRecord['description'];
      if (id is! String ||
          id.isEmpty ||
          name is! String ||
          name.isEmpty ||
          description is! String ||
          description.isEmpty ||
          !sauceIds.add(id)) {
        throw const FormatException(
          'Sauce records require unique IDs, names, and descriptions.',
        );
      }
      sauces.add(
        CountrySauce(
          countryNumber: number,
          country: country,
          id: id,
          name: name,
          description: description,
        ),
      );
    }
  }

  if (countryNumber != 100 ||
      decoded['countryCount'] != countryNumber ||
      decoded['sauceCount'] != sauces.length ||
      sauces.length != 300) {
    throw const FormatException(
      'The sauce catalog must contain exactly 100 countries and 300 sauces.',
    );
  }
  return List.unmodifiable(sauces);
}
