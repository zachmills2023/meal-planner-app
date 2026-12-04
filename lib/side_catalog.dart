import 'dart:convert';

class CountrySide {
  const CountrySide({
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

List<CountrySide> parseSideCatalog(String catalogJson) {
  final decoded = jsonDecode(catalogJson);
  if (decoded is! Map<String, dynamic> ||
      decoded['schemaVersion'] != 1 ||
      decoded['countries'] is! List) {
    throw const FormatException(
      'The side and appetizer catalog has an invalid structure.',
    );
  }

  final sides = <CountrySide>[];
  final countryNames = <String>{};
  final sideIds = <String>{};
  var countryNumber = 0;
  for (final countryRecord in decoded['countries'] as List) {
    if (countryRecord is! Map<String, dynamic>) {
      throw const FormatException('Side catalog countries must be objects.');
    }
    final number = countryRecord['number'];
    final country = countryRecord['name'];
    final sideRecords = countryRecord['sides'];
    if (number is! int ||
        country is! String ||
        country.isEmpty ||
        sideRecords is! List ||
        number != countryNumber + 1 ||
        !countryNames.add(country)) {
      throw const FormatException(
        'Side catalog countries require sequential numbers and unique names.',
      );
    }
    countryNumber = number;

    for (final sideRecord in sideRecords) {
      if (sideRecord is! Map<String, dynamic>) {
        throw const FormatException('Side catalog entries must be objects.');
      }
      final id = sideRecord['id'];
      final name = sideRecord['name'];
      final description = sideRecord['description'];
      if (id is! String ||
          id.isEmpty ||
          name is! String ||
          name.isEmpty ||
          description is! String ||
          description.isEmpty ||
          !sideIds.add(id)) {
        throw const FormatException(
          'Side catalog entries require unique IDs, names, and descriptions.',
        );
      }
      sides.add(
        CountrySide(
          countryNumber: number,
          country: country,
          id: id,
          name: name,
          description: description,
        ),
      );
    }
  }

  if (decoded['countryCount'] != countryNumber ||
      decoded['sideCount'] != sides.length) {
    throw const FormatException(
      'Side catalog counts do not match its country and side entries.',
    );
  }
  return List.unmodifiable(sides);
}
