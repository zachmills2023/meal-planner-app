import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/entree_catalog.dart';
import 'package:meal_planner_app/meal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String catalogJson;

  setUpAll(() async {
    catalogJson =
        await rootBundle.loadString('data/entree_shopping_prototype_30.json');
  });

  test('parses the 30-entry pilot and retains review details', () {
    final meals = parseEntreeShoppingPrototype(catalogJson);

    expect(meals, hasLength(30));
    expect(meals.map((meal) => meal.id).toSet(), hasLength(30));
    expect(
      meals.where((meal) => meal.entreeDetails!.reviewStatus == 'complete'),
      hasLength(3),
    );
    expect(
      meals.where((meal) => meal.entreeDetails!.reviewStatus == 'needs review'),
      hasLength(27),
    );
    expect(meals.first.entreeDetails!.country, 'United States');
    expect(meals.last.entreeDetails!.country, 'Barbados');
    expect(meals.first.entreeDetails!.reviewNote, isNull);
    expect(meals[3].entreeDetails!.reviewNote, isNotEmpty);
  });

  test('preserves source ingredient text and shopping metadata', () {
    final brisket = parseEntreeShoppingPrototype(catalogJson).first;
    final brisketIngredient = brisket.ingredients.first;

    expect(
      brisketIngredient.sourceText,
      '1 whole beef brisket, 5 to 6 lb (2.3 to 2.7 kg), '
      'fat cap trimmed to 1/4 inch',
    );
    expect(brisketIngredient.quantity, 1);
    expect(brisketIngredient.unit, 'count');

    final friedChicken = parseEntreeShoppingPrototype(catalogJson)
        .singleWhere((meal) => meal.id == 'guide:entree:001-3');
    final peanutOil = friedChicken.ingredients.singleWhere(
      (ingredient) => ingredient.name == 'peanut oil',
    );
    final scaledPeanutOil =
        PlannedMeal(meal: friedChicken, servings: 12).scaledQuantity(peanutOil);

    expect(peanutOil.scaleWithServings, isFalse);
    expect(scaledPeanutOil, 8);
  });

  test('rejects a prototype with an incorrect entry count', () {
    final decoded = jsonDecode(catalogJson) as Map<String, dynamic>;
    decoded['entreeCount'] = 29;

    expect(
      () => parseEntreeShoppingPrototype(jsonEncode(decoded)),
      throwsFormatException,
    );
  });

  test('shopping list keeps supplies separate and marks optional items', () {
    final meals = parseEntreeShoppingPrototype(catalogJson);
    final brisket = meals.first;
    final chicken = meals.singleWhere(
      (meal) => meal.id == 'guide:entree:001-3',
    );
    final list = buildShoppingList([
      PlannedMeal(meal: brisket, servings: brisket.servings),
      PlannedMeal(meal: chicken, servings: chicken.servings),
    ]);

    expect(list.any((item) => item.kind == IngredientKind.supply), isTrue);
    expect(list.any((item) => item.optional), isTrue);
    expect(
      list.singleWhere((item) => item.name == 'whole beef brisket').sourceTexts,
      contains(contains('5 to 6 lb')),
    );
    expect(
      list.singleWhere((item) => item.name == 'peanut oil').quantity,
      8,
    );
  });
}
