import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/meal.dart';
import 'package:meal_planner_app/meal_suggester.dart';

void main() {
  final quickMeal = Meal(
    id: 'quick',
    name: 'Quick meal',
    description: 'Ready sooner',
    prepMinutes: 10,
    servings: 1,
    ingredients: [const Ingredient(name: 'rice', quantity: 1, unit: 'cup')],
    instructions: ['Cook the rice.'],
  );
  final matchingMeal = Meal(
    id: 'matching',
    name: 'Matching meal',
    description: 'Uses two available ingredients',
    prepMinutes: 30,
    servings: 1,
    ingredients: [
      const Ingredient(name: 'rice', quantity: 1, unit: 'cup'),
      const Ingredient(name: 'tomato', quantity: 1, unit: 'piece'),
    ],
    instructions: ['Cook the meal.'],
  );

  test('ranks meals with more available ingredients first', () {
    final result = suggestMeals(
      [quickMeal, matchingMeal],
      {'rice', 'tomato'},
    );

    expect(result, [matchingMeal, quickMeal]);
  });

  test('uses shorter preparation time when match counts are equal', () {
    final result = suggestMeals([matchingMeal, quickMeal], {'rice'});

    expect(result, [quickMeal, matchingMeal]);
  });

  test('shows all meals ordered by preparation time when nothing is selected',
      () {
    final result = suggestMeals(sampleMeals, {});

    expect(result.map((meal) => meal.prepMinutes), [15, 18, 20, 25]);
  });
}
