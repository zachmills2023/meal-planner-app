import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/meal.dart';

void main() {
  test('sample meals have complete recipe details and unique ids', () {
    final ids = sampleMeals.map((meal) => meal.id).toSet();

    expect(ids.length, sampleMeals.length);
    expect(
      () => sampleMeals.add(sampleMeals.first),
      throwsUnsupportedError,
    );
    for (final meal in sampleMeals) {
      expect(meal.name, isNotEmpty);
      expect(meal.description, isNotEmpty);
      expect(meal.prepMinutes, greaterThan(0));
      expect(meal.servings, greaterThan(0));
      expect(meal.ingredients, isNotEmpty);
      expect(meal.instructions, isNotEmpty);

      for (final ingredient in meal.ingredients) {
        expect(ingredient.name, isNotEmpty);
        expect(ingredient.quantity, greaterThan(0));
        expect(ingredient.unit, isNotEmpty);
      }
    }
  });

  test('mirin chicken uses equal sauce parts and the requested chicken amount',
      () {
    final meal =
        sampleMeals.singleWhere((meal) => meal.id == 'teriyaki-chicken');
    final ingredientsByName = {
      for (final ingredient in meal.ingredients) ingredient.name: ingredient,
    };

    expect(ingredientsByName['chicken']!.quantity, 10);
    expect(ingredientsByName['chicken']!.unit, 'ounces');
    for (final sauceIngredient in [
      'sugar',
      'mirin',
      'soy sauce',
      'rice wine'
    ]) {
      expect(ingredientsByName[sauceIngredient]!.quantity, 1);
      expect(ingredientsByName[sauceIngredient]!.unit, 'tablespoon');
    }
    expect(ingredientsByName['fresh garlic']!.unit, 'cloves, minced');
    expect(ingredientsByName['onion']!.unit, 'medium, julienned');
  });

  test('recipe ingredient and instruction lists cannot be modified', () {
    final meal = sampleMeals.first;

    expect(
      () => meal.ingredients.add(
        const Ingredient(name: 'salt', quantity: 1, unit: 'pinch'),
      ),
      throwsUnsupportedError,
    );
    expect(
      () => meal.instructions.add('Add salt.'),
      throwsUnsupportedError,
    );
  });

  test('ingredient quantities scale proportionally to serving count', () {
    final ingredient = sampleMeals.first.ingredients.first;

    expect(
      ingredient.quantityForServings(originalServings: 2, desiredServings: 3),
      1.5,
    );
    expect(
      ingredient.quantityForServings(originalServings: 2, desiredServings: 1),
      0.5,
    );
  });

  test('shopping list combines scaled amounts for matching ingredients', () {
    final meal = sampleMeals[1];
    final shoppingList = buildShoppingList([
      PlannedMeal(meal: meal, servings: 3),
      PlannedMeal(meal: meal, servings: 2),
    ]);

    final rice = shoppingList.singleWhere((item) => item.name == 'rice');
    final egg = shoppingList.singleWhere((item) => item.name == 'egg');

    expect(rice.quantity, 5);
    expect(rice.unit, 'cups');
    expect(egg.quantity, 2.5);
    expect(egg.unit, 'large');
    expect(
      shoppingList.map((item) => item.name).toList(),
      ['carrot', 'egg', 'rice', 'soy sauce'],
    );
  });
}
