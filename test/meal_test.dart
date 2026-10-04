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
}
