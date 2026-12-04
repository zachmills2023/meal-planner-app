import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/meal.dart';
import 'package:meal_planner_app/meal_database.dart';
import 'package:meal_planner_app/sauce_catalog.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  test('loads 100 countries including five sauces for Italy', () async {
    final catalog = parseSauceCatalog(
      await rootBundle.loadString('data/sauce_catalog.json'),
    );

    expect(catalog, hasLength(302));
    final italianSauces = catalog.where((sauce) => sauce.country == 'Italy');
    expect(italianSauces, hasLength(5));
    expect(
      italianSauces.skip(3).map((sauce) => (sauce.id, sauce.name)),
      [('025-4', 'Sugo all’Arrabbiata'), ('025-5', 'Sugo all’Amatriciana')],
    );
    expect(catalog.map((sauce) => sauce.countryNumber).toSet(), hasLength(100));
    expect(
      catalog
          .where((sauce) => sauce.country == 'Mexico')
          .map((sauce) => sauce.name),
      ['Mole Poblano', 'Salsa Verde', 'Guacamole / Pico de Gallo'],
    );
    expect(
      catalog.singleWhere((sauce) => sauce.name == 'Béchamel').country,
      'France',
    );
  });

  test('persists custom meal composition and scales component portions',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('meal-planner-custom-test-');
    final path = '${directory.path}/meal_planner.db';
    var database = await MealPlannerDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
      catalogSeeds: const [],
    );
    const composition = MealComposition(
      countryNumber: 2,
      country: 'Mexico',
      sauceId: '002-2',
      sauceName: 'Salsa Verde',
      sauceDescription: 'Roasted tomatillo sauce.',
      protein: 'chicken',
      carbohydrate: 'rice',
      vegetable: 'broccoli',
      sideCountryNumber: 2,
      sideCountry: 'Mexico',
      sideId: 'mexico-side-1',
      sideName: 'Guacamole',
      sideDescription: 'Avocado with lime.',
    );

    try {
      final savedMeal = await database.saveComposedMeal(
        composition: composition,
        day: 'Friday',
        slot: 'dinner',
        servings: 3,
      );
      expect(savedMeal.prepMinutes, isNull);
      expect(savedMeal.ingredients, hasLength(5));
      expect(
        savedMeal.ingredients.every(
          (ingredient) =>
              ingredient.quantity == 1 && ingredient.unit == 'portion',
        ),
        isTrue,
      );
      expect(await database.getPlannedMeals(), [
        {
          'day': 'Friday',
          'slot': 'dinner',
          'meal_id': composition.mealId,
          'servings': 3,
        },
      ]);
      await database.close();

      database = await MealPlannerDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        catalogSeeds: const [],
      );
      final restoredMeal = (await database.getMeals()).single;
      expect(restoredMeal.id, composition.mealId);
      expect(restoredMeal.prepMinutes, isNull);
      expect(restoredMeal.composition?.sauceName, 'Salsa Verde');
      expect(restoredMeal.composition?.vegetable, 'broccoli');
      expect(restoredMeal.composition?.sideCountry, 'Mexico');
      expect(restoredMeal.composition?.sideName, 'Guacamole');

      final shoppingList = buildShoppingList([
        PlannedMeal(meal: restoredMeal, servings: 3),
      ]);
      expect(shoppingList, hasLength(5));
      expect(shoppingList.every((item) => item.quantity == 3), isTrue);
      expect(shoppingList.every((item) => item.unit == 'portion'), isTrue);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
