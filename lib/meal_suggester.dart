import 'meal.dart';

List<Meal> suggestMeals(
    Iterable<Meal> meals, Set<String> availableIngredients) {
  final rankedMeals = meals.map((meal) {
    final matchCount = meal.ingredients
        .where((ingredient) => availableIngredients.contains(ingredient.name))
        .length;
    return (meal: meal, matchCount: matchCount);
  }).toList();

  rankedMeals.sort((a, b) {
    final matchesComparison = b.matchCount.compareTo(a.matchCount);
    if (matchesComparison != 0) {
      return matchesComparison;
    }
    final firstPrepTime = a.meal.prepMinutes;
    final secondPrepTime = b.meal.prepMinutes;
    if (firstPrepTime == null && secondPrepTime != null) {
      return 1;
    }
    if (firstPrepTime != null && secondPrepTime == null) {
      return -1;
    }
    return (firstPrepTime ?? 0).compareTo(secondPrepTime ?? 0);
  });

  return rankedMeals.map((rankedMeal) => rankedMeal.meal).toList();
}
