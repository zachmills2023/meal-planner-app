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
    return a.meal.prepMinutes.compareTo(b.meal.prepMinutes);
  });

  return rankedMeals.map((rankedMeal) => rankedMeal.meal).toList();
}
