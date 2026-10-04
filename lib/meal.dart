class Ingredient {
  const Ingredient({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  final double quantity;
  final String unit;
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
]);
