import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/side_catalog.dart';

void main() {
  test('parses side and appetizer choices from a country catalog', () {
    final catalog = parseSideCatalog('''
      {
        "schemaVersion": 1,
        "countryCount": 1,
        "sideCount": 2,
        "countries": [
          {
            "number": 1,
            "name": "Mexico",
            "sides": [
              {
                "id": "mexico-side-1",
                "name": "Guacamole",
                "description": "Avocado with lime."
              },
              {
                "id": "mexico-side-2",
                "name": "Esquites",
                "description": "Street corn salad."
              }
            ]
          }
        ]
      }
    ''');

    expect(catalog, hasLength(2));
    expect(catalog.first.country, 'Mexico');
    expect(catalog.first.name, 'Guacamole');
    expect(catalog.last.id, 'mexico-side-2');
  });

  test('accepts an empty catalog while side data is being curated', () {
    expect(
      parseSideCatalog('''
        {
          "schemaVersion": 1,
          "countryCount": 0,
          "sideCount": 0,
          "countries": []
        }
      '''),
      isEmpty,
    );
  });

  test('rejects catalog counts that do not match entries', () {
    expect(
      () => parseSideCatalog('''
        {
          "schemaVersion": 1,
          "countryCount": 1,
          "sideCount": 2,
          "countries": [
            {
              "number": 1,
              "name": "Mexico",
              "sides": [
                {
                  "id": "mexico-side-1",
                  "name": "Guacamole",
                  "description": "Avocado with lime."
                }
              ]
            }
          ]
        }
      '''),
      throwsFormatException,
    );
  });
}
