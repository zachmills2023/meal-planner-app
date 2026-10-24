class Ingredient {
  const Ingredient({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  final double quantity;
  final String unit;

  double quantityForServings({
    required int originalServings,
    required int desiredServings,
  }) {
    return quantity * desiredServings / originalServings;
  }
}

class Meal {
  Meal({
    required this.id,
    required this.name,
    required this.description,
    required this.prepMinutes,
    required this.servings,
    required List<Ingredient> ingredients,
    required List<String> instructions,
  })  : ingredients = List.unmodifiable(ingredients),
        instructions = List.unmodifiable(instructions);

  final String id;
  final String name;
  final String description;
  final int prepMinutes;
  final int servings;
  final List<Ingredient> ingredients;
  final List<String> instructions;
}

class PlannedMeal {
  const PlannedMeal({required this.meal, required this.servings});

  final Meal meal;
  final int servings;

  double scaledQuantity(Ingredient ingredient) {
    return ingredient.quantityForServings(
      originalServings: meal.servings,
      desiredServings: servings,
    );
  }
}

class ShoppingListItem {
  const ShoppingListItem({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  final double quantity;
  final String unit;
}

List<ShoppingListItem> buildShoppingList(
  Iterable<PlannedMeal> plannedMeals,
) {
  final items = <String, ShoppingListItem>{};

  for (final plannedMeal in plannedMeals) {
    for (final ingredient in plannedMeal.meal.ingredients) {
      final normalizedName = ingredient.name.trim().toLowerCase();
      final normalizedUnit = ingredient.unit.trim().toLowerCase();
      final key = '$normalizedName\u0000$normalizedUnit';
      final existing = items[key];
      items[key] = ShoppingListItem(
        name: existing?.name ?? ingredient.name.trim(),
        quantity:
            (existing?.quantity ?? 0) + plannedMeal.scaledQuantity(ingredient),
        unit: existing?.unit ?? ingredient.unit.trim(),
      );
    }
  }

  final result = items.values.toList()
    ..sort((first, second) {
      final nameOrder =
          first.name.toLowerCase().compareTo(second.name.toLowerCase());
      return nameOrder != 0
          ? nameOrder
          : first.unit.toLowerCase().compareTo(second.unit.toLowerCase());
    });
  return List.unmodifiable(result);
}

final sampleMeals = List<Meal>.unmodifiable([
  Meal(
    id: 'tomato-chickpea-bowl',
    name: 'Tomato Chickpea Bowl',
    description: 'A quick, filling bowl with greens and rice.',
    prepMinutes: 18,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'chickpeas', quantity: 1, unit: 'can'),
      const Ingredient(name: 'tomato', quantity: 1, unit: 'medium'),
      const Ingredient(name: 'spinach', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'rice', quantity: 1, unit: 'cup'),
    ],
    instructions: [
      'Cook the rice according to its package directions.',
      'Warm the chickpeas and chopped tomato in a pan.',
      'Stir in the spinach until wilted, then serve over rice.',
    ],
  ),
  Meal(
    id: 'vegetable-fried-rice',
    name: 'Vegetable Fried Rice',
    description: 'A simple way to use leftover rice and vegetables.',
    prepMinutes: 15,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'rice', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'egg', quantity: 1, unit: 'large'),
      const Ingredient(name: 'carrot', quantity: 1, unit: 'medium'),
      const Ingredient(name: 'soy sauce', quantity: 1, unit: 'tablespoon'),
    ],
    instructions: [
      'Dice the carrot and cook it in a lightly oiled pan until tender.',
      'Add the egg and scramble until fully cooked.',
      'Stir in the rice and soy sauce; cook until hot.',
    ],
  ),
  Meal(
    id: 'tomato-spinach-pasta',
    name: 'Tomato Spinach Pasta',
    description: 'Pasta tossed with tomato, spinach, and parmesan.',
    prepMinutes: 20,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'pasta', quantity: 180, unit: 'grams'),
      const Ingredient(name: 'tomato', quantity: 1, unit: 'cup, chopped'),
      const Ingredient(name: 'spinach', quantity: 2, unit: 'cups'),
      const Ingredient(name: 'parmesan', quantity: 2, unit: 'tablespoons'),
    ],
    instructions: [
      'Cook the pasta according to its package directions.',
      'Warm the chopped tomato in a pan, then add the spinach.',
      'Toss the sauce with the drained pasta and top with parmesan.',
    ],
  ),
  Meal(
    id: 'teriyaki-chicken',
    name: 'Teriyaki Chicken',
    description:
        'Chicken with julienned onion in a sweet-savory, equal-parts sauce.',
    prepMinutes: 25,
    servings: 2,
    ingredients: [
      const Ingredient(name: 'chicken', quantity: 10, unit: 'ounces'),
      const Ingredient(name: 'sugar', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'mirin', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'soy sauce', quantity: 1, unit: 'tablespoon'),
      const Ingredient(name: 'rice wine', quantity: 1, unit: 'tablespoon'),
      const Ingredient(
        name: 'fresh garlic',
        quantity: 2,
        unit: 'cloves, minced',
      ),
      const Ingredient(name: 'onion', quantity: 1, unit: 'medium, julienned'),
      const Ingredient(
        name: 'neutral oil',
        quantity: 1,
        unit: 'teaspoon',
      ),
    ],
    instructions: [
      'Whisk together the sugar, mirin, soy sauce, and rice wine.',
      'Cut the chicken into bite-sized pieces. Heat the oil in a pan over '
          'medium-high heat, then add the chicken and cook until browned and '
          'cooked through to 165 F.',
      'Add the julienned onion and cook until it begins to soften. Stir in the '
          'minced fresh garlic and cook for about 30 seconds.',
      'Pour in the sauce and simmer, stirring, about 2 minutes or until '
          'thickened and coats the chicken and onion.',
    ],
  ),
]);
